// lib/services/payment_service.dart
import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'api_client.dart';
import 'stripe_init.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio de pagos: integración con Stripe y backend.
class PaymentService {
  PaymentService({ApiClient? api})
      : _api = api ??
            ApiClient(
              tokenProvider: () async {
                // Read the auth token persisted by AuthService (same key)
                final prefs = await SharedPreferences.getInstance();
                return prefs.getString('auth_token_v1');
              },
            );

  final ApiClient _api;

  /// Crea un payment method con Stripe y luego realiza la compra en el backend
  /// Retorna la respuesta del endpoint /app/purchase/
  /// Sends a purchase request to the backend. Expects numeric ids as the
  /// backend requires: `store_id` and `product_id` as integers.
  Future<Map<String, dynamic>> processPurchaseWithStripe({
    int? storeId,
    required int productId,
    required int quantity,
  }) async {
    // 0. Diagnostic info: ensure Stripe native SDK was initialized
    if (kDebugMode) {
      final publishable = Stripe.publishableKey;
      final masked = publishable.length > 8
          ? '${publishable.substring(0, 8)}...${publishable.substring(publishable.length - 8)}'
          : publishable;
      print(
          '[PaymentService] StripeInit.initialized=${StripeInit.initialized}');
      print('[PaymentService] Stripe.publishableKey(masked)=$masked');
      print('[PaymentService] Creando PaymentMethod con Stripe...');
    }

    try {
      // Some backends expect a legacy `token` field (tok_...). We create
      // a PaymentMethod (pm_...) and include it as `token` for compatibility
      // (temporary fallback) so the server receives a value.
      final paymentMethod = await Stripe.instance.createPaymentMethod(
        params: const PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(),
        ),
      );

      // Note: we don't create a legacy token here because createToken's
      // signature varies between plugin versions and caused build errors.
      // We rely on the created PaymentMethod (pm_...) and include it as
      // `token` for backend compatibility (temporary fallback).

      final paymentMethodId = paymentMethod.id;
      if (kDebugMode) {
        print('[PaymentService] PaymentMethod creado: $paymentMethodId');
      }

      // 2. Enviar al backend /app/purchase/
      final payload = <String, dynamic>{
        'product_id': productId,
        'quantity': quantity,
        'payment_method_id': paymentMethodId,
      };

      // For backwards-compatibility include a `token` field. Prefer the
      // backend to accept `payment_method_id` in the future.
      // Use the login token (if available) as the `token` the backend expects.
      final prefs = await SharedPreferences.getInstance();
      final loginToken = prefs.getString('auth_token_v1');
      if (loginToken != null && loginToken.isNotEmpty) {
        // send the login token in the body as well for backends that expect it
        payload['token'] = loginToken;
        if (kDebugMode) {
          final masked = loginToken.length > 10
              ? '${loginToken.substring(0, 6)}...${loginToken.substring(loginToken.length - 4)}'
              : loginToken;
          print(
              '[PaymentService] Using login token in payload (masked): $masked');
        }
      } else {
        // fallback: include paymentMethodId so validation for `token` passes
        payload['token'] = paymentMethodId;
      }

      if (storeId != null) payload['store_id'] = storeId;

      if (kDebugMode) {
        print('[PaymentService] Enviando POST /app/purchase/ con: $payload');
      }

      final data = await _api.post('/app/purchase/', body: payload);

      if (kDebugMode) {
        print('[PaymentService] Respuesta del servidor: $data');
      }

      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on StripeException catch (se, st) {
      // Stripe SDK returned a StripeException — print detailed fields
      if (kDebugMode) {
        print('[PaymentService] StripeException caught: ${se.toString()}');
        try {
          print('[PaymentService] StripeException.error: ${se.error}');
        } catch (_) {}
        print('[PaymentService] StackTrace: $st');
      }
      return <String, dynamic>{'error': 'Stripe error: ${se.toString()}'};
    } catch (e, st) {
      if (kDebugMode) {
        print('[PaymentService] Error procesando pago: $e');
        print('[PaymentService] StackTrace: $st');
      }
      return <String, dynamic>{'error': e.toString()};
    }
  }

  /// Ejemplo: consultar estado de pago
  Future<Map<String, dynamic>> getPaymentStatus(String paymentId) async {
    final data = await _api.get('/payments/$paymentId');
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }
}
