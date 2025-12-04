import 'package:flutter/foundation.dart';
import 'api_client_factory.dart';
import 'api_exception.dart';
import 'api_client.dart';

/// Servicio para gestionar las llamadas al backend relacionadas con el carrito.
/// Endpoints proporcionados por el usuario:
/// - POST /cart/add  { productId, quantity }
/// - GET  /cart      (obtiene el carrito del usuario, agrupado por tienda)
/// - PATCH /cart/update/{productID} { quantity }
/// - DELETE /cart/remove/{productID}
/// - DELETE /cart/clear
class CartService {
  CartService({ApiClient? api})
      : _api = api ?? ApiClientFactory.createWithAuth();

  final ApiClient _api;

  Future<dynamic> getCart() async {
    try {
      final res = await _api.get('/cart');
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] getCart failed: ${e.message}');
      }
      rethrow;
    }
  }

  Future<dynamic> addItem(int productId, int quantity) async {
    try {
      final payload = {'productId': productId, 'quantity': quantity};
      final res = await _api.post('/cart/add', body: payload);
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] addItem failed: ${e.message}');
      }
      rethrow;
    }
  }

  Future<dynamic> updateItem(int productId, int quantity) async {
    try {
      final payload = {'quantity': quantity};
      final res = await _api.patch('/cart/update/$productId', body: payload);
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] updateItem failed: ${e.message}');
      }
      rethrow;
    }
  }

  Future<dynamic> removeItem(int productId) async {
    try {
      final res = await _api.delete('/cart/remove/$productId');
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] removeItem failed: ${e.message}');
      }
      rethrow;
    }
  }

  Future<dynamic> clearCart() async {
    try {
      final res = await _api.delete('/cart/clear');
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] clearCart failed: ${e.message}');
      }
      rethrow;
    }
  }

  /// GENERAL mode: pay cart per store. Each store generates its own PaymentIntent.
  /// POST /cart/pay { paymentMethodId }
  Future<dynamic> payCart({required String paymentMethodId}) async {
    try {
      final payload = {'paymentMethodId': paymentMethodId};
      final res = await _api.post('/cart/pay', body: payload);
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] payCart failed: ${e.message}');
      }
      rethrow;
    }
  }

  /// GENERAL physical purchases (no Stripe): registers physical purchases per store
  /// and reserves items for 72 hours. POST /cart/pay/physical (no body)
  Future<dynamic> payCartPhysical() async {
    try {
      final res = await _api.post('/cart/pay/physical');
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] payCartPhysical failed: ${e.message}');
      }
      rethrow;
    }
  }

  /// STORE mode: pay only for the active store. Single PaymentIntent.
  /// POST /cart/pay/store/{storeId} { paymentMethodId }
  Future<dynamic> payStore(
      {required String storeId, required String paymentMethodId}) async {
    try {
      final payload = {'paymentMethodId': paymentMethodId};
      final res = await _api.post('/cart/pay/store/$storeId', body: payload);
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] payStore failed: ${e.message}');
      }
      rethrow;
    }
  }

  /// STORE mode physical purchases: registers physical purchases for the given store.
  /// POST /cart/pay/physical/store/{storeId}
  Future<dynamic> payPhysicalStore({required String storeId}) async {
    try {
      final res = await _api.post('/cart/pay/physical/store/$storeId');
      return res;
    } on ApiException catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('[CartService] payPhysicalStore failed: ${e.message}');
      }
      rethrow;
    }
  }
}
