import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'data_service.dart';

// --- MODELO DE PRODUCTO ---
class SkinProduct {
  final String id;
  final String name;
  final int price;
  final String rarity;
  final String? urlPrefix;
  final int requiredAds;
  final bool isRealMoney;

  SkinProduct({
    required this.id,
    required this.name,
    required this.price,
    this.rarity = 'Común',
    this.urlPrefix,
    this.requiredAds = 0,
    this.isRealMoney = false,
  });

  factory SkinProduct.fromFirestore(Map<String, dynamic> data) {
    return SkinProduct(
      id: data['id'] ?? '',
      name: data['name'] ?? 'Sin nombre',
      price: (data['price'] ?? 0).toInt(),
      rarity: data['rarity'] ?? 'Común',
      urlPrefix: data['url_prefix'],
      requiredAds: (data['requiredAds'] ?? 0).toInt(),
      isRealMoney: data['isRealMoney'] ?? false,
    );
  }
}

// --- SERVICIO DE TIENDA ---
class StoreService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static const int pricePowerUp = 200;
  static const int adsRequiredForSkin = 10; 

  static Stream<List<SkinProduct>> getAvailableSkinsStream() {
    return _db.collection('skins').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => SkinProduct.fromFirestore(doc.data()))
          .toList();
    });
  }

  static Stream<DocumentSnapshot?> getUserDataStream() {
    String? uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _db.collection('users').doc(uid).snapshots();
  }

  static Future<void> checkAndInitUser() async {
    try {
      User? currentUser = _auth.currentUser;
      if (currentUser == null) {
        UserCredential credential = await _auth.signInAnonymously();
        currentUser = credential.user;
      }
      if (currentUser == null) return;

      String uid = currentUser.uid;
      DocumentReference userRef = _db.collection('users').doc(uid);
      DocumentSnapshot userDoc = await userRef.get();

      if (!userDoc.exists) {
        String localName = await DataService.getPlayerName() ?? "Jugador";
        int localCoins = await DataService.getCoinsLocal();

        await userRef.set({
          'uid': uid,
          'name': localName,
          'coins': localCoins > 0 ? localCoins : 100,
          'score': 0,
          'level': 1,
          'inventory': {
            'skins': ['common'],
            'hint': 3,
            'undo': 3,
          },
          'lastUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        if (localCoins == 0) {
          await DataService.saveCoins(100, isIncrement: false, isCloudSync: false);
        }
      } else {
        await DataService.syncCloudToLocal();
      }
    } catch (e) {
      debugPrint("Error Init Store: $e");
    }
  }

  static Future<bool> buySkin(SkinProduct skin, int currentCoins) async {
    String? uid = _auth.currentUser?.uid;
    if (uid == null || currentCoins < skin.price) return false;

    try {
      // En Web no descargamos, usamos el urlPrefix directamente en el Widget de imagen
      if (!kIsWeb && skin.urlPrefix != null && skin.id != 'common') {
        bool downloaded = await _downloadSkinFiles(skin.id, skin.urlPrefix!);
        if (!downloaded) return false; 
      }

      int newBalance = currentCoins - skin.price;
      await _db.collection('users').doc(uid).update({
        'coins': newBalance,
        'inventory.skins': FieldValue.arrayUnion([skin.id])
      });

      await DataService.saveCoins(newBalance, isIncrement: false, isCloudSync: false);
      await DataService.addOwnedSkin(skin.id);
      return true;
    } catch (e) {
      debugPrint("Error buySkin: $e");
      return false;
    }
  }

  static Future<bool> buyPowerUp(String type, int currentCoins) async {
    String? uid = _auth.currentUser?.uid;
    if (uid == null || currentCoins < pricePowerUp) return false;
    try {
      int newBalance = currentCoins - pricePowerUp;
      await _db.collection('users').doc(uid).update({
        'coins': newBalance,
        'inventory.$type': FieldValue.increment(1)
      });
      await DataService.saveCoins(newBalance, isIncrement: false, isCloudSync: false);
      await DataService.addPowerUpStock(type, 1);
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> watchAdForSkin(SkinProduct skin, int currentAdsWatched) async {
    String? uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    try {
      int targetAds = skin.requiredAds > 0 ? skin.requiredAds : adsRequiredForSkin;

      if (currentAdsWatched + 1 >= targetAds) {
        if (!kIsWeb && skin.urlPrefix != null) {
          await _downloadSkinFiles(skin.id, skin.urlPrefix!);
        }
        
        await _db.collection('users').doc(uid).update({
          'ads_watched_for_skin.${skin.id}': FieldValue.delete(),
          'inventory.skins': FieldValue.arrayUnion([skin.id])
        });
        await DataService.addOwnedSkin(skin.id);
        return true; 
      } else {
        // CORRECCIÓN: Usamos update con dot notation para no pisar otros contadores
        await _db.collection('users').doc(uid).update({
          'ads_watched_for_skin.${skin.id}': FieldValue.increment(1)
        });
        return false; 
      }
    } catch (e) {
      debugPrint("Error en watchAdForSkin: $e");
      return false;
    }
  }
  
  static Future<void> updateGlobalAndSeasonRanking({
    int totalScore = 0,
    String? name,
    int maxLevel = 1,
    String? countryCode,
    int coins = 0,
    int pointsEarned = 0, 
    int levelsGained = 0, 
  }) async {
    try {
      String? uid = _auth.currentUser?.uid;
      if (uid == null) return;

      Map<String, dynamic> updates = {
        'coins': coins,
        'score': totalScore,
        'level': maxLevel,
        'lastUpdate': FieldValue.serverTimestamp(),
      };

      if (name != null && name.isNotEmpty) updates['name'] = name;
      if (countryCode != null) updates['countryCode'] = countryCode;

      await _db.collection('users').doc(uid).update(updates);
      await DataService.saveCoins(coins, isIncrement: false, isCloudSync: false);
    } catch (e) {
      debugPrint("Error en Sync Final: $e");
    }
  }

  static Future<bool> _downloadSkinFiles(String skinId, String prefix) async {
    if (kIsWeb) return true; // No hay sistema de archivos directo en Web

    final dio = Dio();
    try {
      final directory = await getApplicationDocumentsDirectory();
      final String skinPath = '${directory.path}/skins/$skinId';
      
      final dir = Directory(skinPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      // Descarga paralela para mejorar rendimiento
      List<Future> downloads = [];
      for (int i = 1; i <= 12; i++) {
        String url = "$prefix$i.png";
        String savePath = "$skinPath/$i.png";
        downloads.add(dio.download(url, savePath));
      }
      
      await Future.wait(downloads);
      return true;
    } catch (e) {
      debugPrint("Error descargando archivos ($skinId): $e");
      return false;
    }
  }

  static Future<void> addPowerUpGift(String type) async {
    String? uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _db.collection('users').doc(uid).update({
        'inventory.$type': FieldValue.increment(1)
      });
      await DataService.addPowerUpStock(type, 1);
    } catch (e) {
      debugPrint("Error addPowerUpGift: $e");
    }
  }
}