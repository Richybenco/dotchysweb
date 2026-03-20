import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DataService {
  // --- CONFIGURACIÓN DINÁMICA ---
  static int adsFrequency = 5; 

  // --- LÓGICA DINÁMICA DE TEMPORADA ---
  static String get _dynamicSeasonId {
    DateTime now = DateTime.now();
    String year = now.year.toString();
    String month = now.month.toString().padLeft(2, '0');
    String fortnight = now.day <= 15 ? "A" : "B";
    return "${year}_${month}_$fortnight";
  }

  // --- KEYS LOCALES ---
  static const String _levelKey = "unlocked_level";
  static const String _starsKeyPrefix = "stars_level_";
  static const String _hintKey = "powerup_hint";
  static const String _undoKey = "powerup_undo";
  static const String _themeKey = "is_dark_mode";
  static const String _skinKey = "active_skin_folder";
  static const String _ownedSkinsKey = "owned_skins_list";
  static const String _playerNameKey = "player_name";
  static const String _countryCodeKey = "player_country"; 
  static const String _totalScoreKey = "total_score";
  static const String _coinsKey = "player_coins"; 
  static const String _musicKey = "music_enabled";
  static const String _sfxKey = "sfx_enabled";

  static CollectionReference get _userCollection => FirebaseFirestore.instance.collection('users');
  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  // --- MÉTODOS REQUERIDOS POR REGISTRATION Y WIN SCREEN ---

  /// Retorna el puntaje total guardado localmente (Usado en RegistrationDialog)
  static Future<int> getTotalScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_totalScoreKey) ?? 0;
  }

  /// Retorna las monedas guardadas localmente (Usado en RegistrationDialog y WinScreen)
  static Future<int> getCoinsLocal() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_coinsKey) ?? 0;
  }

  // --- MÉTODOS DE LOGIN Y RECOMPENSAS ---

  static Future<void> handleUserLogin(String uid) async {
    final userDoc = _userCollection.doc(uid);
    final doc = await userDoc.get();

    if (!doc.exists) {
      await userDoc.set({
        'uid': uid,
        'coins': 0,
        'level': 1,
        'score': 0,
        'name': "Jugador",
        'countryCode': "MX",
        'inventory': {
          'hint': 3,
          'undo': 3,
        },
        'skins': ['common'],
        'lastLogin': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_hintKey, 3);
      await prefs.setInt(_undoKey, 3);
      await prefs.setInt(_levelKey, 1);
      await prefs.setInt(_coinsKey, 0);
      await prefs.setInt(_totalScoreKey, 0);
    } else {
      final data = doc.data() as Map<String, dynamic>;
      if (!data.containsKey('inventory')) {
        await userDoc.set({
          'inventory': {'hint': 3, 'undo': 3}
        }, SetOptions(merge: true));
      }
      await syncCloudToLocal();
    }
  }

  static Future<Map<String, dynamic>?> autoDistributeAndClaim() async {
    if (_uid == null) return null;
    try {
      final rewardQuery = await _userCollection.doc(_uid).collection('pending_rewards').get();
      if (rewardQuery.docs.isNotEmpty) {
        final doc = rewardQuery.docs.first;
        final data = doc.data();
        final result = {
          'rank': data['rank'] ?? 0,
          'seasonId': data['seasonId'] ?? "N/A",
          'amount': data['amount'] ?? 0,
          'message': data['message'] ?? "¡Premio de Temporada!",
        };
        await saveCoins(result['amount'] as int, isIncrement: true);
        await doc.reference.delete();
        return result;
      }
    } catch (e) {
      debugPrint("Error en recompensas: $e");
    }
    return null;
  }

  // --- MÉTODOS DE AUDIO ---
  static Future<void> saveMusicEnabled(bool enabled) async => (await SharedPreferences.getInstance()).setBool(_musicKey, enabled);
  static Future<void> saveSfxEnabled(bool enabled) async => (await SharedPreferences.getInstance()).setBool(_sfxKey, enabled);
  static Future<bool> getMusicEnabled() async => (await SharedPreferences.getInstance()).getBool(_musicKey) ?? true;
  static Future<bool> getSfxEnabled() async => (await SharedPreferences.getInstance()).getBool(_sfxKey) ?? true;

  // --- MÉTODOS DE MONEDAS ---

  static Future<void> saveCoins(int amount, {bool isIncrement = true, bool isCloudSync = true}) async {
    final prefs = await SharedPreferences.getInstance();
    int currentCoins = prefs.getInt(_coinsKey) ?? 0;
    int newTotal = isIncrement ? currentCoins + amount : amount;
    await prefs.setInt(_coinsKey, newTotal);

    if (isCloudSync && _uid != null) {
      await _userCollection.doc(_uid).set({
        'coins': isIncrement ? FieldValue.increment(amount) : amount,
      }, SetOptions(merge: true));
    }
  }

  static Future<int> getCoins() async => (await SharedPreferences.getInstance()).getInt(_coinsKey) ?? 0;

  // --- PROGRESO Y SCORE ---

  static Future<int> getStars(int level) async => (await SharedPreferences.getInstance()).getInt('$_starsKeyPrefix$level') ?? 0;
  static Future<int> getScoreLocal() async => (await SharedPreferences.getInstance()).getInt(_totalScoreKey) ?? 0;

  static Future<void> saveLevelProgress(int finishedLevel, int starsObtained, int pointsToEarn, {int coinsToEarn = 25}) async {
    if (_uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    
    int previousStars = prefs.getInt('$_starsKeyPrefix$finishedLevel') ?? 0;
    if (starsObtained > previousStars) {
      await prefs.setInt('$_starsKeyPrefix$finishedLevel', starsObtained);
    }

    try {
      final userDoc = await _userCollection.doc(_uid).get(const GetOptions(source: Source.server));
      int currentMaxLevel = 1;
      int currentGlobalScore = 0;
      int currentCoins = 0;

      if (userDoc.exists) {
        Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
        currentMaxLevel = (userData['level'] ?? 1).toInt();
        currentGlobalScore = (userData['score'] ?? 0).toInt();
        currentCoins = (userData['coins'] ?? 0).toInt();
      }

      bool isNewLevel = finishedLevel >= currentMaxLevel;
      int levelToSave = isNewLevel ? finishedLevel + 1 : currentMaxLevel;
      int scoreToAdd = isNewLevel ? pointsToEarn : 0;
      int coinsToAdd = isNewLevel ? coinsToEarn : 0;

      await _syncLevelDataToCloud(
        uid: _uid!,
        globalScore: currentGlobalScore + scoreToAdd,
        seasonScoreDelta: scoreToAdd,
        nextLevel: levelToSave,
        totalCoins: currentCoins + coinsToAdd,
      );

      await prefs.setInt(_levelKey, levelToSave);
      await prefs.setInt(_totalScoreKey, currentGlobalScore + scoreToAdd);
      await prefs.setInt(_coinsKey, currentCoins + coinsToAdd);

    } catch (e) {
      debugPrint("Error Sincronización: $e");
    }
  }

  static Future<void> _syncLevelDataToCloud({
    required String uid, 
    required int globalScore, 
    required int seasonScoreDelta,
    required int nextLevel, 
    required int totalCoins
  }) async {
    final name = await getPlayerName() ?? "Jugador";
    final country = await getCountryCode();
    WriteBatch batch = FirebaseFirestore.instance.batch();
    
    DocumentReference userDoc = _userCollection.doc(uid);
    DocumentReference globalRankingDoc = FirebaseFirestore.instance.collection('rankings').doc('global').collection('scores').doc(uid);
    DocumentReference seasonRankingDoc = FirebaseFirestore.instance.collection('seasons').doc(_dynamicSeasonId).collection('scores').doc(uid);

    batch.set(userDoc, {
      'name': name,
      'countryCode': country,
      'level': nextLevel,
      'score': globalScore,
      'coins': totalCoins,
      'lastUpdate': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    batch.set(globalRankingDoc, {
      'name': name, 'countryCode': country, 'level': nextLevel, 'score': globalScore, 'lastUpdate': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    
    batch.set(seasonRankingDoc, {
      'uid': uid, 'name': name, 'countryCode': country,
      'score': FieldValue.increment(seasonScoreDelta),
      'lastUpdate': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    
    await batch.commit();
  }

  // --- POWER UPS (SISTEMA DE ANUNCIOS Y STOCK) ---

  static Future<int> getPowerUpStock(String type) async {
    final prefs = await SharedPreferences.getInstance();
    String key = (type == "hint") ? _hintKey : _undoKey;
    return prefs.getInt(key) ?? 0;
  }

  static Future<void> addPowerUpStock(String type, int amount) async {
    final prefs = await SharedPreferences.getInstance();
    String key = (type == "hint") ? _hintKey : _undoKey;
    
    int current = prefs.getInt(key) ?? 0; 
    await prefs.setInt(key, current + amount);
    
    if (_uid != null) {
      await _userCollection.doc(_uid).set({
        'inventory': {
          type: FieldValue.increment(amount)
        }
      }, SetOptions(merge: true));
    }
  }

  static Future<void> consumePowerUp(String type) async {
    final prefs = await SharedPreferences.getInstance();
    String key = (type == "hint") ? _hintKey : _undoKey;
    
    int current = prefs.getInt(key) ?? 0;
    if (current > 0) {
      await prefs.setInt(key, current - 1);
      if (_uid != null) {
        await _userCollection.doc(_uid).set({
          'inventory': {
            type: FieldValue.increment(-1)
          }
        }, SetOptions(merge: true));
      }
    }
  }

  // --- SKINS Y PERFIL ---

  static Future<void> addOwnedSkin(String skinId) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> skins = prefs.getStringList(_ownedSkinsKey) ?? ['common'];
    if (!skins.contains(skinId)) {
      skins.add(skinId);
      await prefs.setStringList(_ownedSkinsKey, skins);
      if (_uid != null) await _userCollection.doc(_uid).set({'skins': FieldValue.arrayUnion([skinId])}, SetOptions(merge: true));
    }
  }

  static Future<void> saveActiveSkin(String skinFolder) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_skinKey, skinFolder);
    if (_uid != null) await _userCollection.doc(_uid).set({'activeSkin': skinFolder}, SetOptions(merge: true));
  }

  static Future<void> savePlayerName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_playerNameKey, name);
    if (_uid != null) {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      batch.set(_userCollection.doc(_uid), {'name': name}, SetOptions(merge: true));
      batch.set(FirebaseFirestore.instance.collection('rankings').doc('global').collection('scores').doc(_uid), {'name': name}, SetOptions(merge: true));
      batch.set(FirebaseFirestore.instance.collection('seasons').doc(_dynamicSeasonId).collection('scores').doc(_uid), {'name': name}, SetOptions(merge: true));
      await batch.commit();
    }
  }

  static Future<String?> getPlayerName() async => (await SharedPreferences.getInstance()).getString(_playerNameKey);

  static Future<void> saveCountryCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    String cleanCode = code.trim().toUpperCase();
    await prefs.setString(_countryCodeKey, cleanCode);
    if (_uid != null) await _userCollection.doc(_uid).set({'countryCode': cleanCode}, SetOptions(merge: true));
  }

  static Future<String> getCountryCode() async => (await SharedPreferences.getInstance()).getString(_countryCodeKey) ?? "MX"; 

  // --- CONFIGURACIÓN SISTEMA Y SYNC ---

  static Future<bool> getTheme() async => (await SharedPreferences.getInstance()).getBool(_themeKey) ?? false;
  static Future<void> saveTheme(bool isDark) async => (await SharedPreferences.getInstance()).setBool(_themeKey, isDark);
  static Future<int> getUnlockedLevel() async => (await SharedPreferences.getInstance()).getInt(_levelKey) ?? 1;

  static Future<void> syncCloudToLocal() async {
    if (_uid == null) return;
    try {
      final userDoc = await _userCollection.doc(_uid).get(const GetOptions(source: Source.server));
      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        final prefs = await SharedPreferences.getInstance();
        
        if (data.containsKey('score')) await prefs.setInt(_totalScoreKey, (data['score'] as num).toInt());
        if (data.containsKey('level')) await prefs.setInt(_levelKey, (data['level'] as num).toInt());
        if (data.containsKey('coins')) await prefs.setInt(_coinsKey, (data['coins'] as num).toInt());
        if (data.containsKey('name')) await prefs.setString(_playerNameKey, data['name']);
        if (data.containsKey('countryCode')) await prefs.setString(_countryCodeKey, data['countryCode']);
        
        if (data.containsKey('inventory')) {
          final inv = data['inventory'] as Map<String, dynamic>;
          await prefs.setInt(_hintKey, (inv['hint'] ?? 0).toInt());
          await prefs.setInt(_undoKey, (inv['undo'] ?? 0).toInt());
        }

        if (data.containsKey('skins')) {
          await prefs.setStringList(_ownedSkinsKey, List<String>.from(data['skins']));
        }
      }
    } catch (e) {
      debugPrint("Error sync: $e");
    }
  }
}