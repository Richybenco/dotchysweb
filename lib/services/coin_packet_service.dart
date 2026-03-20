import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class CoinPacket {
  final String id;
  final String name;
  final int coins;
  final String price;

  CoinPacket({required this.id, required this.name, required this.coins, required this.price});
}

class CoinPacketService {
  static final InAppPurchase _iap = InAppPurchase.instance;
  static StreamSubscription<List<PurchaseDetails>>? _subscription;

  // 1. ESCUCHADOR DE COMPRAS (Optimizado para evitar el error de Stream)
  static void initPurchaseListener(Function onComplete) {
    // Si ya existe una suscripción, no creamos otra
    if (_subscription != null) return;

    final Stream<List<PurchaseDetails>> purchaseUpdated = _iap.purchaseStream;
    
    _subscription = purchaseUpdated.listen((purchaseDetailsList) {
      _listenToPurchaseUpdated(purchaseDetailsList, onComplete);
    }, onDone: () {
      _subscription?.cancel();
      _subscription = null;
    }, onError: (error) {
      debugPrint("ERROR EN COMPRA: $error");
      _subscription?.cancel();
      _subscription = null;
    });
  }

  static void _listenToPurchaseUpdated(List<PurchaseDetails> purchaseDetailsList, Function onComplete) async {
    for (var purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.pending) {
        debugPrint("Compra pendiente...");
      } else {
        if (purchaseDetails.status == PurchaseStatus.error) {
          debugPrint("Error de compra: ${purchaseDetails.error}");
        } else if (purchaseDetails.status == PurchaseStatus.purchased ||
                   purchaseDetails.status == PurchaseStatus.restored) {
          
          // Entregar el producto en Firestore
          bool deliverSuccess = await _deliverProduct(purchaseDetails);
          
          if (deliverSuccess) {
            // Solo completar la compra si se entregó con éxito en el servidor
            if (purchaseDetails.pendingCompletePurchase) {
              await _iap.completePurchase(purchaseDetails);
            }
            onComplete();
          }
        }
        
        // Si la compra falló o se canceló, también hay que cerrarla en algunos casos
        if (purchaseDetails.status == PurchaseStatus.error || purchaseDetails.status == PurchaseStatus.canceled) {
           if (purchaseDetails.pendingCompletePurchase) {
              await _iap.completePurchase(purchaseDetails);
           }
        }
      }
    }
  }

  // 2. ENTREGA DE PRODUCTO (Validación mejorada)
  static Future<bool> _deliverProduct(PurchaseDetails purchase) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final docRef = FirebaseFirestore.instance.collection('users').doc(user.uid);

    try {
      // Caso: Packs de Monedas (Consumibles)
      if (purchase.productID.startsWith('pack_')) {
        int amountToAdd = 0;
        // Extraemos el número del ID (ej: pack_500 -> 500)
        final String amountStr = purchase.productID.split('_').last;
        amountToAdd = int.tryParse(amountStr) ?? 0;

        if (amountToAdd > 0) {
          await docRef.update({
            'coins': FieldValue.increment(amountToAdd),
          });
          debugPrint("✅ $amountToAdd monedas entregadas");
          return true;
        }
      }

      // Caso: Skins (No consumibles)
      if (purchase.productID.startsWith('skin_')) {
        String skinId = purchase.productID.replaceFirst('skin_', '');
        await docRef.update({
          'inventory.skins': FieldValue.arrayUnion([skinId]),
        });
        debugPrint("✅ Skin $skinId entregada");
        return true;
      }
      
      return false;
    } catch (e) {
      debugPrint("❌ Error en entrega Firestore: $e");
      return false;
    }
  }

  // 3. PROCESO DE COMPRA
  static void buyPack(String productId) async {
    final bool available = await _iap.isAvailable();
    if (!available) return;

    // Consultar detalles del producto desde Google Play
    final ProductDetailsResponse response = await _iap.queryProductDetails({productId});

    if (response.notFoundIDs.isNotEmpty || response.productDetails.isEmpty) {
      debugPrint("Producto no encontrado en Google Play: $productId");
      return;
    }

    final PurchaseParam purchaseParam = PurchaseParam(productDetails: response.productDetails.first);
    
    if (productId.startsWith('skin_')) {
      await _iap.buyNonConsumable(purchaseParam: purchaseParam);
    } else {
      await _iap.buyConsumable(purchaseParam: purchaseParam);
    }
  }

  // 4. RESTAURAR COMPRAS
  static Future<void> restorePurchases() async {
    debugPrint("Restaurando compras...");
    await _iap.restorePurchases();
  }

  // 5. STREAM PARA LA UI
  static Stream<List<CoinPacket>> getCoinPacksStream() {
    // Usamos Stream.fromIterable para que sea un stream fresco cada vez que se pide
    return Stream.fromIterable([
      [
        CoinPacket(id: 'pack_500', name: 'Pequeño Botín', coins: 500, price: '0.99 USD'),
        CoinPacket(id: 'pack_2000', name: 'Gran Cofre', coins: 2000, price: '2.99 USD'),
        CoinPacket(id: 'pack_10000', name: 'Super Cofre', coins: 10000, price: '4.99 USD'),
      ]
    ]);
  }
}