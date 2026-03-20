import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// FUNCIÓN GLOBAL: Esta es la que llama main.dart mediante seeder.seedAll()
Future<void> seedAll() async {
  try {
    debugPrint("🚀 [ADMIN] Iniciando carga de datos remotos...");
    await SeederService.ejecutarSubidaDeSkins();
    await SeederService.ejecutarSubidaDePacks();
    debugPrint("✅ [ADMIN] Sincronización completa.");
  } catch (e) {
    debugPrint("❌ [ADMIN] Error crítico en la subida: $e");
  }
}

class SeederService {
  
  static Future<void> ejecutarSubidaDeSkins() async {
    final db = FirebaseFirestore.instance;

    /// Tipos de unlock_type permitidos:
    /// 'coins' -> Se compra con monedas acumuladas.
    /// 'money' -> Pago real (In-App Purchase).
    /// 'ads'   -> Se desbloquea viendo X cantidad de videos.
    
    List<Map<String, dynamic>> misSkins = [
      // --- SKINS GRATIS O POR MONEDAS ---
      
      {
        "id": "marina", 
        "name": "Vida Marina", 
        "price": 1800, 
        "unlock_type": "coins", 
        "requiredAds": 0
      },
      

    ];

    for (var skin in misSkins) {
      String id = skin['id'];
      // Generamos la URL de los assets dinámicamente según tu repositorio de GitHub
      String prefix = "https://raw.githubusercontent.com/Richybenco/dotchys-assets/main/skins/$id/";

      await db.collection('skins').doc("skin_$id").set({
        "id": id,
        "name": skin['name'],
        "price": skin['price'] ?? 0,
        "unlock_type": skin['unlock_type'], 
        "price_label": skin['price_label'] ?? "", 
        "product_id": skin['product_id'] ?? "",
        "url_prefix": prefix,
        "active": true,
        "requiredAds": skin['requiredAds'] ?? 0, 
        "isRealMoney": (skin['unlock_type'] == 'money'),
        "updated_at": FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      debugPrint("✅ Skin subida: $id");
    }
  }

  static Future<void> ejecutarSubidaDePacks() async {
    final db = FirebaseFirestore.instance;

    List<Map<String, dynamic>> misPacks = [
      {"id": "pack_500", "name": "Bolsa de Monedas", "coins": 500, "price_label": "\$0.99 USD"},
      {"id": "pack_2000", "name": "Saco de Monedas", "coins": 2000, "price_label": "\$2.99 USD"},
      {"id": "pack_10000", "name": "Cofre de Monedas", "coins": 10000, "price_label": "\$4.99 USD"},
    ];

    for (var pack in misPacks) {
      await db.collection('coin_packs').doc(pack['id']).set({
        ...pack,
        "active": true,
        "updated_at": FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint("✅ Pack subido: ${pack['id']}");
    }
  }
}