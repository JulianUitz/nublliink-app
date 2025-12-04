// lib/services/store_service.dart
import 'dart:convert' as convert;
import 'package:shared_preferences/shared_preferences.dart' as sp;

import '../models/store_info.dart';
import 'api_client.dart';
import 'api_client_factory.dart';

/// Servicio para gestionar información de tiendas
/// Endpoints relacionados:
/// - GET /app/store/{id}: Obtener información pública de una tienda
/// IMPORTANTE: Requiere autenticación (token JWT)
class StoreService {
  final ApiClient _api;

  StoreService({ApiClient? api})
      : _api = api ?? ApiClientFactory.createWithAuth();

  /// 1️⃣ OBTENER INFORMACIÓN PÚBLICA DE UNA TIENDA
  /// Endpoint: GET /app/store/{id}
  /// Parámetro: id de la tienda (puede ser numérico o string)P
  /// Retorna: Información completa de la tienda
  Future<StoreInfo> fetchStoreById(String storeId) async {
    // Intentar GET /app/store/{id}
    try {
      final response = await _api.get('/app/store/$storeId');

      // Si viene envuelto en { ok: true, data: {...} }
      if (response is Map<String, dynamic>) {
        final Map<String, dynamic> candidate =
            response['data'] is Map<String, dynamic>
                ? Map<String, dynamic>.from(response['data'])
                : (response['store'] is Map<String, dynamic>
                    ? Map<String, dynamic>.from(response['store'])
                    : response);

        return StoreInfo.fromJson(candidate);
      }

      // Si viene una lista, tomar el primer elemento
      if (response is List && response.isNotEmpty && response[0] is Map) {
        return StoreInfo.fromJson(Map<String, dynamic>.from(response[0]));
      }

      throw Exception('Respuesta inválida del servidor');
    } catch (e) {
      // Re-lanzar como excepción específica para la UI
      throw Exception('No se pudo obtener información de la tienda: $e');
    }
  }

  /// 2️⃣ (OPCIONAL) BUSCAR TIENDAS POR UBICACIÓN
  /// Si tu backend soporta búsqueda por coordenadas
  /// Endpoint: GET /app/store?lat=20.123&lon=-89.456&radius=5
  Future<List<StoreInfo>> searchStoresNearby({
    required double latitude,
    required double longitude,
    double radiusKm = 5.0,
  }) async {
    final response = await _api.get('/app/store', query: {
      'lat': latitude.toString(),
      'lon': longitude.toString(),
      'radius': radiusKm.toString(),
    });

    if (response is! List) {
      // Si viene envuelto: { "stores": [...] }
      if (response is Map<String, dynamic> && response['stores'] is List) {
        final list = response['stores'] as List;
        return list
            .whereType<Map>()
            .map((item) => StoreInfo.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
      return [];
    }

    return response
        .whereType<Map>()
        .map((item) => StoreInfo.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// 3️⃣ (OPCIONAL) OBTENER PRODUCTOS DE UNA TIENDA
  /// Si tu backend tiene endpoint separado para productos
  /// Endpoint: GET /app/store/{id}/products
  Future<List<Map<String, dynamic>>> fetchStoreProducts(String storeId) async {
    final response = await _api.get('/app/store/$storeId/products');

    if (response is List) {
      return response
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    if (response is Map && response['products'] is List) {
      return (response['products'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    return [];
  }

  /// 4️⃣ OBTENER LISTADO COMPLETO DE TIENDAS (endpoint público)
  /// Endpoint: GET /web/stores
  /// Cachea el resultado en SharedPreferences bajo la clave 'cached_web_stores'
  Future<List<StoreInfo>> fetchAllStores({bool forceRefresh = false}) async {
    try {
      final prefs = await sp.SharedPreferences.getInstance();
      if (!forceRefresh) {
        final cached = prefs.getString('cached_web_stores');
        if (cached != null && cached.isNotEmpty) {
          try {
            final decoded = convert.jsonDecode(cached);
            if (decoded is Map && decoded['data'] is List) {
              final list = decoded['data'] as List;
              return list
                  .whereType<Map>()
                  .map((e) => StoreInfo.fromJson(Map<String, dynamic>.from(e)))
                  .toList();
            }
          } catch (_) {}
        }
      }

      final response = await _api.get('/web/stores');
      if (response is Map && response['data'] is List) {
        final list = (response['data'] as List)
            .whereType<Map>()
            .map((e) => StoreInfo.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        try {
          await prefs.setString(
              'cached_web_stores', convert.jsonEncode(response));
        } catch (_) {}
        return list;
      }

      // Si viene una lista directa
      if (response is List) {
        final list = response
            .whereType<Map>()
            .map((e) => StoreInfo.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        try {
          await prefs.setString(
              'cached_web_stores', convert.jsonEncode({'data': response}));
        } catch (_) {}
        return list;
      }

      return [];
    } catch (e) {
      throw Exception('No se pudo obtener listado de tiendas: $e');
    }
  }
}
