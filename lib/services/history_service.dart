// lib/services/history_service.dart
import '../models/search_history.dart';
import 'api_client.dart';
import 'api_client_factory.dart';

/// Servicio para gestionar el historial de búsquedas del usuario
/// Endpoints relacionados:
/// - GET /app/mobile/mine: Obtener historial de búsquedas
/// - GET /app/history/mine/{id}: Obtener detalle de una búsqueda específica
/// IMPORTANTE: Requiere autenticación (token JWT)
class HistoryService {
  final ApiClient _api;

  HistoryService({ApiClient? api})
      : _api = api ?? ApiClientFactory.createWithAuth();

  /// 1️⃣ OBTENER HISTORIAL COMPLETO DEL USUARIO
  /// Endpoint: GET /app/mobile/mine
  /// Retorna: Lista de búsquedas ordenadas por fecha (más reciente primero)
  Future<List<SearchHistory>> fetchUserHistory() async {
    // PASO 1: Hacer petición GET al backend
    final response = await _api.get('/app/history/mine');

    // PASO 2: Validar que la respuesta sea una lista
    if (response is! List) {
      // Si el backend envuelve la lista en un objeto, ej: { "data": [...] }
      if (response is Map<String, dynamic> && response['data'] is List) {
        final list = response['data'] as List;
        return list
            .whereType<Map>()
            .map((item) =>
                SearchHistory.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
      return []; // Si no es lista, retornar vacío
    }

    // PASO 3: Convertir cada item JSON a modelo SearchHistory
    final histories = response
        .whereType<Map>() // Filtrar solo objetos válidos
        .map((item) => SearchHistory.fromJson(Map<String, dynamic>.from(item)))
        .toList();

    // PASO 4: Ordenar por fecha (más reciente primero)
    histories.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return histories;
  }

  /// 2️⃣ OBTENER DETALLE DE UNA BÚSQUEDA ESPECÍFICA
  /// Endpoint: GET /app/history/mine/{id}
  /// Retorna: Mapa con toda la info del análisis (stores, products, materials, etc.)
  /// Transforma la respuesta del backend al formato esperado por ProductDetailScreen
  Future<Map<String, dynamic>> fetchSearchDetail(String searchId) async {
    final response = await _api.get('/app/history/mine/$searchId');

    // El backend devuelve: { "ok": true, "data": { "input": {...}, "outputs": [...] } }
    if (response is Map<String, dynamic> && response['ok'] == true) {
      final data = response['data'];

      if (data is Map<String, dynamic>) {
        final input = data['input'] as Map<String, dynamic>?;
        final outputs = data['outputs'] as List?;

        // Construir el análisis desde el primer output
        if (outputs != null && outputs.isNotEmpty) {
          final firstOutput = outputs.first as Map<String, dynamic>;
          final analysisResponse =
              firstOutput['response'] as Map<String, dynamic>? ?? {};

          // Agregar información del input (imagen original, fecha)
          return {
            ...analysisResponse, // stores, materials, available, success
            'id': searchId,
            'imageUrl': input?['query'], // URL de la imagen escaneada
            'source': _extractFileName(input?['query']), // Nombre del archivo
            'createdAt': input?['created_at'], // Fecha de creación
            'type': input?['type'], // Tipo (image, text, etc.)
          };
        }
      }
    }

    // Fallback: retornar estructura mínima
    return <String, dynamic>{};
  }

  /// Helper: Extraer nombre de archivo de una URL
  String? _extractFileName(dynamic url) {
    if (url is! String) return null;
    try {
      final uri = Uri.parse(url);
      final segments = uri.pathSegments;
      return segments.isNotEmpty ? segments.last : null;
    } catch (_) {
      return null;
    }
  }

  /// 3️⃣ (OPCIONAL) ELIMINAR UNA BÚSQUEDA DEL HISTORIAL
  /// Si tu backend soporta DELETE
  Future<void> deleteSearch(String searchId) async {
    await _api.delete('/app/mobile/mine/$searchId');
  }
}
