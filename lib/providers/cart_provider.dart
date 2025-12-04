import 'package:flutter/foundation.dart';
import '../services/cart_service.dart';

class CartItem {
  final String productId;
  final String name;
  final double price;
  final String imageUrl;
  final bool isReservation;
  final int? backendProductId; // numeric id in backend
  final int? storeId;
  int quantity;

  CartItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.imageUrl,
    this.isReservation = false,
    this.backendProductId,
    this.storeId,
    this.quantity = 1,
  });
}

class CartProvider with ChangeNotifier {
  final Map<String, CartItem> _items = {};
  final CartService _service;
  bool _isCheckingOut = false;

  bool get isBusy => _isCheckingOut;

  CartProvider({CartService? service}) : _service = service ?? CartService();

  Map<String, CartItem> get items => {..._items};

  int get itemCount => _items.length;

  double get total {
    var total = 0.0;
    _items.forEach((key, item) {
      total += item.price * (item.quantity);
    });
    return total;
  }

  /// Optimistic add: update locally, then call backend. If backend fails,
  /// rollback and call onError with the error message (if provided).
  Future<void> addItem({
    required String productId,
    required String name,
    required double price,
    required String imageUrl,
    bool isReservation = false,
    int quantity = 1,
    int? backendProductId,
    int? storeId,
    Function(String)? onError,
  }) async {
    if (_items.containsKey(productId)) {
      final existing = _items[productId]!;
      final oldQty = existing.quantity;
      existing.quantity += quantity;
      notifyListeners();

      try {
        if (backendProductId != null) {
          await _service.addItem(backendProductId, quantity);
        }
      } catch (e) {
        existing.quantity = oldQty;
        notifyListeners();
        if (onError != null) onError(e.toString());
      }
      return;
    }

    final item = CartItem(
      productId: productId,
      name: name,
      price: price,
      imageUrl: imageUrl,
      isReservation: isReservation,
      backendProductId: backendProductId,
      storeId: storeId,
      quantity: quantity,
    );

    _items.putIfAbsent(productId, () => item);
    notifyListeners();

    try {
      if (backendProductId != null) {
        await _service.addItem(backendProductId, quantity);
      }
    } catch (e) {
      _items.remove(productId);
      notifyListeners();
      if (onError != null) onError(e.toString());
    }
  }

  /// Update quantity locally and on server. Rolls back on failure.
  Future<void> updateQuantity(String productId, int quantity,
      {Function(String)? onError}) async {
    if (!_items.containsKey(productId)) return;
    final existing = _items[productId]!;
    final oldQty = existing.quantity;

    if (quantity <= 0) {
      _items.remove(productId);
      notifyListeners();
    } else {
      existing.quantity = quantity;
      notifyListeners();
    }

    try {
      if (existing.backendProductId != null) {
        await _service.updateItem(existing.backendProductId!, quantity);
      }
    } catch (e) {
      // rollback
      if (oldQty <= 0) {
        _items[productId] = existing..quantity = oldQty;
      } else {
        existing.quantity = oldQty;
      }
      notifyListeners();
      if (onError != null) onError(e.toString());
    }
  }

  /// Optimistic remove
  Future<void> removeItem(String productId, {Function(String)? onError}) async {
    final existing = _items.remove(productId);
    notifyListeners();
    if (existing == null) return;

    try {
      if (existing.backendProductId != null) {
        await _service.removeItem(existing.backendProductId!);
      }
    } catch (e) {
      // restore on failure
      _items[productId] = existing;
      notifyListeners();
      if (onError != null) onError(e.toString());
    }
  }

  /// Clear cart locally and on server
  Future<void> clear({Function(String)? onError}) async {
    final snapshot = Map<String, CartItem>.from(_items);
    _items.clear();
    notifyListeners();

    try {
      await _service.clearCart();
    } catch (e) {
      _items.addAll(snapshot);
      notifyListeners();
      if (onError != null) onError(e.toString());
    }
  }

  /// Checkout (GENERAL): pay cart per store using Stripe PaymentMethods.
  /// On success: clear entire local cart.
  Future<dynamic> checkoutGeneral({
    required String paymentMethodId,
    Function(String)? onError,
  }) async {
    if (_isCheckingOut) throw Exception('Checkout already in progress');
    _isCheckingOut = true;
    notifyListeners();
    final snapshot = Map<String, CartItem>.from(_items);
    try {
      final res = await _service.payCart(paymentMethodId: paymentMethodId);
      _items.clear();
      return res;
    } catch (e) {
      // rollback is just restoring snapshot
      _items
        ..clear()
        ..addAll(snapshot);
      if (onError != null) onError(e.toString());
      rethrow;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }

  /// Checkout (GENERAL physical): register physical purchases per store.
  /// On success: clear entire local cart.
  Future<dynamic> checkoutPhysical({Function(String)? onError}) async {
    if (_isCheckingOut) throw Exception('Checkout already in progress');
    _isCheckingOut = true;
    notifyListeners();
    final snapshot = Map<String, CartItem>.from(_items);
    try {
      final res = await _service.payCartPhysical();
      _items.clear();
      return res;
    } catch (e) {
      _items
        ..clear()
        ..addAll(snapshot);
      if (onError != null) onError(e.toString());
      rethrow;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }

  /// Checkout (STORE mode): pay only items that belong to [storeId].
  /// On success: remove only the items of that store from local cart.
  Future<dynamic> checkoutStore({
    required int storeId,
    required String paymentMethodId,
    Function(String)? onError,
  }) async {
    if (_isCheckingOut) throw Exception('Checkout already in progress');
    _isCheckingOut = true;
    notifyListeners();
    final snapshot = Map<String, CartItem>.from(_items);
    try {
      final res = await _service.payStore(
          storeId: storeId.toString(), paymentMethodId: paymentMethodId);

      // remove only items from that store
      final keysToRemove = _items.entries
          .where((e) => e.value.storeId == storeId)
          .map((e) => e.key)
          .toList();
      for (final k in keysToRemove) {
        _items.remove(k);
      }
      return res;
    } catch (e) {
      // restore snapshot
      _items
        ..clear()
        ..addAll(snapshot);
      if (onError != null) onError(e.toString());
      rethrow;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }

  /// Checkout (STORE physical): register physical purchases for a given store.
  /// On success: remove only the items of that store from local cart.
  Future<dynamic> checkoutPhysicalStore({
    required int storeId,
    Function(String)? onError,
  }) async {
    if (_isCheckingOut) throw Exception('Checkout already in progress');
    _isCheckingOut = true;
    notifyListeners();
    final snapshot = Map<String, CartItem>.from(_items);
    try {
      final res = await _service.payPhysicalStore(storeId: storeId.toString());
      final keysToRemove = _items.entries
          .where((e) => e.value.storeId == storeId)
          .map((e) => e.key)
          .toList();
      for (final k in keysToRemove) {
        _items.remove(k);
      }
      return res;
    } catch (e) {
      _items
        ..clear()
        ..addAll(snapshot);
      if (onError != null) onError(e.toString());
      rethrow;
    } finally {
      _isCheckingOut = false;
      notifyListeners();
    }
  }

  /// Fetch cart from server and replace local state (best called after login)
  Future<void> fetchCart({Function(String)? onError}) async {
    try {
      final res = await _service.getCart();
      // Expecting response like: { items: [ { productId, name, price, imageUrl, quantity, storeId } ] }
      if (res is Map && res['items'] is List) {
        _items.clear();
        for (final dynamic it in res['items']) {
          if (it is Map<String, dynamic>) {
            final pid = (it['productId'] ?? it['backendProductId'] ?? it['id'])
                .toString();
            final qty =
                (it['quantity'] is num) ? (it['quantity'] as num).toInt() : 1;
            _items[pid] = CartItem(
              productId: pid,
              name: (it['name'] ?? '') as String,
              price:
                  (it['price'] is num) ? (it['price'] as num).toDouble() : 0.0,
              imageUrl: (it['imageUrl'] ?? '') as String,
              quantity: qty,
              backendProductId: it['productId'] is num
                  ? (it['productId'] as num).toInt()
                  : null,
              storeId:
                  it['storeId'] is num ? (it['storeId'] as num).toInt() : null,
            );
          }
        }
        notifyListeners();
      }
    } catch (e) {
      if (onError != null) onError(e.toString());
    }
  }
}
