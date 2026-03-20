import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import 'package:flame/cache.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SkinService {
  static String currentSkin = "common";
  static List<String> ownedSkins = ["common"];
  static List<Map<String, dynamic>> availableSkins = [];
  static final Map<int, Sprite> _dotSprites = {};
  static Images imageCache = Images();

  static final _db = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;

  // Paleta de seguridad de 12 colores vibrantes
  static final List<Color> _fallbackColors = [
    const Color(0xFFFF1744), // 1. Rojo
    const Color(0xFF00E676), // 2. Verde
    const Color(0xFF2979FF), // 3. Azul
    const Color(0xFFFFEA00), // 4. Amarillo
    const Color(0xFFD500F9), // 5. Púrpura
    const Color(0xFFFF9100), // 6. Naranja
    const Color(0xFF00E5FF), // 7. Cian
    const Color(0xFFF50057), // 8. Rosa
    const Color(0xFF1DE9B6), // 9. Turquesa
    const Color(0xFF76FF03), // 10. Lima
    const Color(0xFF651FFF), // 11. Índigo
    const Color(0xFF3E2723), // 12. Marrón
  ];

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    currentSkin = prefs.getString("active_skin_folder") ?? "common";
    ownedSkins = prefs.getStringList("owned_skins_list") ?? ["common"];
    
    await syncSkinsFromFirestore();
    await loadCurrentSkinSprites();
  }

  // --- LÓGICA DE COMPRA CON MONEDAS ---
  static Future<bool> buyWithCoins(String skinId, int price) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;

    final userRef = _db.collection('users').doc(uid);
    
    return await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      int currentCoins = snapshot.data()?['coins'] ?? 0;

      if (currentCoins >= price) {
        transaction.update(userRef, {
          'coins': FieldValue.increment(-price),
          'inventory.skins': FieldValue.arrayUnion([skinId]),
        });
        return true;
      }
      return false;
    });
  }

  // --- LÓGICA DE PROGRESO POR ANUNCIOS ---
  static Future<void> incrementAdProgress(String skinId, int requiredAds) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    final userRef = _db.collection('users').doc(uid);

    await userRef.update({
      'ad_progress.$skinId': FieldValue.increment(1),
    });

    final snap = await userRef.get();
    int current = (snap.data()?['ad_progress']?[skinId] ?? 0);

    if (current >= requiredAds) {
      await userRef.update({
        'inventory.skins': FieldValue.arrayUnion([skinId]),
        'ad_progress.$skinId': FieldValue.delete(),
      });
      debugPrint("🎉 Skin $skinId desbloqueada por anuncios!");
    }
  }

  static Future<int> getAdProgress(String skinId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return 0;
    final snap = await _db.collection('users').doc(uid).get();
    return (snap.data()?['ad_progress']?[skinId] ?? 0);
  }

  // --- SINCRONIZACIÓN Y CARGA ---
  static Future<void> syncSkinsFromFirestore() async {
    try {
      final snapshot = await _db.collection('skins').get();
      availableSkins = snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      debugPrint("❌ Error sincronizando skins: $e");
    }
  }

  static Future<void> updateOwnedSkinsLocal(List<String> skins) async {
    ownedSkins = skins;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList("owned_skins_list", skins);
  }

  static Future<void> setSkin(String skinId) async {
    currentSkin = skinId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("active_skin_folder", skinId);
    await loadCurrentSkinSprites();
  }

  static Future<void> loadCurrentSkinSprites() async {
    _dotSprites.clear();
    if (currentSkin == "common") {
      for (int i = 1; i <= 12; i++) {
        try {
          _dotSprites[i] = await Sprite.load('skins/common/$i.png');
        } catch (e) {
          debugPrint("Aviso: No se encontró el sprite local $i para common");
        }
      }
      return;
    }

    try {
      final skinData = availableSkins.firstWhere(
        (s) => s['id'] == currentSkin,
        orElse: () => {},
      );

      if (skinData.isEmpty) {
        currentSkin = "common";
        await loadCurrentSkinSprites();
        return;
      }

      final String? baseUrl = skinData['url_prefix'];

      for (int i = 1; i <= 12; i++) {
        File file = await _getLocalFile(currentSkin, i);
        if (!await file.exists() && baseUrl != null) {
          await Dio().download("$baseUrl$i.png", file.path);
        }

        final bytes = await file.readAsBytes();
        final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
        final ui.ImageDescriptor descriptor = await ui.ImageDescriptor.encoded(buffer);
        final ui.Codec codec = await descriptor.instantiateCodec();
        final ui.FrameInfo frameInfo = await codec.getNextFrame();
        _dotSprites[i] = Sprite(frameInfo.image);
      }
    } catch (e) {
      debugPrint("❌ Error cargando sprites: $e");
      currentSkin = "common";
      await loadCurrentSkinSprites();
    }
  }

  static Future<File> _getLocalFile(String skinId, int index) async {
    final directory = await getApplicationDocumentsDirectory();
    final path = "${directory.path}/skins/$skinId";
    if (!await Directory(path).exists()) {
      await Directory(path).create(recursive: true);
    }
    return File("$path/$index.png");
  }

  static Sprite? getSpriteForId(int id) => _dotSprites[id];

  // --- LÓGICA DE COLOR CORREGIDA ---
  static Color getColorForId(int id) {
    // 1. Si el ID está en el rango de nuestra paleta de seguridad (1-12), lo usamos siempre
    // Esto asegura que cada línea tenga su color único incluso si Firestore falla.
    if (id >= 1 && id <= _fallbackColors.length) {
      return _fallbackColors[id - 1];
    }

    // 2. Si el ID es mayor a 12 (niveles muy grandes), intentamos buscar en Firestore
    if (availableSkins.isNotEmpty) {
      final skinData = availableSkins.firstWhere(
        (s) => s['id'] == currentSkin,
        orElse: () => {},
      );
      
      final List? colors = skinData['colors'];
      if (colors != null && colors.isNotEmpty) {
        int index = (id - 1) % colors.length;
        try {
          return Color(int.parse(colors[index].toString()));
        } catch (e) {
          return _fallbackColors[id % _fallbackColors.length];
        }
      }
    }

    // 3. Si todo falla, hacemos un ciclo sobre los 12 colores básicos
    return _fallbackColors[(id - 1) % _fallbackColors.length];
  }
}