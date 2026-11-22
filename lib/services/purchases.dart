import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Einmalkauf "Pro" (schaltet eigene Feeds frei).
class ProService extends ChangeNotifier {
  bool _purchased = false;
  bool storeAvailable = false;
  bool pending = false;
  String? lastError;
  ProductDetails? product;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  SharedPreferences? _prefs;

  bool get isPro => kUnlockPro || _purchased;
  String get priceLabel => product?.price ?? '';

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    _purchased = prefs.getBool('pro') ?? false;
    await refreshStore(restore: true);
  }

  /// Verbindet sich mit Google Play und lädt die Produktdetails (bei Bedarf
  /// erneut, z. B. wenn das Gerät beim Start offline war).
  Future<void> refreshStore({bool restore = false}) async {
    try {
      final iap = InAppPurchase.instance;
      storeAvailable = await iap.isAvailable();
      if (!storeAvailable) {
        notifyListeners();
        return;
      }
      _sub ??= iap.purchaseStream.listen(_onPurchases, onError: (_) {
        pending = false;
        notifyListeners();
      });
      final response = await iap.queryProductDetails({kProProductId});
      if (response.productDetails.isNotEmpty) {
        product = response.productDetails.first;
      }
      if (restore) {
        await iap.restorePurchases();
      }
    } catch (_) {
      storeAvailable = false;
    }
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID == kProProductId) {
        switch (p.status) {
          case PurchaseStatus.pending:
            pending = true;
            lastError = null;
            notifyListeners();
          case PurchaseStatus.purchased:
          case PurchaseStatus.restored:
            _purchased = true;
            pending = false;
            lastError = null;
            await _prefs?.setBool('pro', true);
            notifyListeners();
          case PurchaseStatus.error:
            pending = false;
            lastError = p.error?.message;
            notifyListeners();
          case PurchaseStatus.canceled:
            pending = false;
            notifyListeners();
        }
      }
      if (p.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(p);
        } catch (_) {}
      }
    }
  }

  /// Startet den Kauf. `false`, wenn der Store oder das Produkt fehlt.
  Future<bool> buy() async {
    if (!storeAvailable || product == null) {
      await refreshStore();
    }
    final prod = product;
    if (!storeAvailable || prod == null) return false;
    lastError = null;
    try {
      return await InAppPurchase.instance
          .buyNonConsumable(purchaseParam: PurchaseParam(productDetails: prod));
    } catch (_) {
      return false;
    }
  }

  Future<void> restore() async {
    if (!storeAvailable) {
      await refreshStore();
    }
    if (!storeAvailable) return;
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (_) {}
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
