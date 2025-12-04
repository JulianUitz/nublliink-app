// lib/services/product_service.dart
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import 'api_client.dart';

/// Servicio de productos: preparado para empezar a consumir la API.
/// Ajusta las rutas según tu backend real.
class ProductService {
  ProductService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  /// Ejemplo: obtener lista de productos
  Future<List<dynamic>> fetchProducts({int page = 1, int limit = 20}) async {
    final data = await _api.get('/products', query: {
      'page': page,
      'limit': limit,
    });
    if (kDebugMode) {
      // Útil para confirmar la URL base
      // ignore: avoid_print
      print('GET ${AppConfig.apiBaseUrl}products -> $data');
    }
    if (data is List) return data;
    if (data is Map && data['items'] is List) {
      return List<dynamic>.from(data['items']);
    }
    return <dynamic>[];
  }

  /// Ejemplo: obtener detalle de producto
  Future<Map<String, dynamic>> getProduct(String id) async {
    final data = await _api.get('/products/$id');
    if (data is Map<String, dynamic>) return data;
    return <String, dynamic>{};
  }
}
