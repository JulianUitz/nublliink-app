// lib/models/search_history.dart

/// Modelo para representar una búsqueda del historial
/// Corresponde a la respuesta de GET /app/mobile/mine
class SearchHistory {
  final String id;
  final String? imageUrl; // URL de la imagen escaneada
  final DateTime createdAt;
  final List<String> materials; // Materiales detectados (ej: ["audífonos"])
  final bool available; // Si encontró productos
  final String? source; // Nombre del archivo fuente
  final Map<String, dynamic>?
      responseRaw; // Raw response (stores, materials as strings, etc.)

  SearchHistory({
    required this.id,
    this.imageUrl,
    required this.createdAt,
    this.materials = const [],
    this.available = false,
    this.source,
    this.responseRaw,
  });

  /// Constructor desde JSON (lo que devuelve el backend)
  factory SearchHistory.fromJson(Map<String, dynamic> json) {
    // Parsear fecha: puede venir como "2025-11-08T10:30:00Z" o timestamp
    DateTime date;
    try {
      final createdField =
          json['createdAt'] ?? json['created_at'] ?? json['date'];
      if (createdField is String) {
        date = DateTime.parse(createdField);
      } else if (createdField is int) {
        date = DateTime.fromMillisecondsSinceEpoch(createdField);
      } else {
        date = DateTime.now();
      }
    } catch (_) {
      date = DateTime.now();
    }

    // Parsear materiales (puede ser array de strings)
    List<String> mats = [];
    // Algunos endpoints devuelven la info anidada dentro de 'data' -> 'input'/'outputs'
    Map<String, dynamic>? rawResponse;
    // Si el JSON trae la estructura { data: { input: {...}, outputs: [...] } }
    if (json['data'] is Map) {
      final data = Map<String, dynamic>.from(json['data']);
      final input = data['input'] as Map<String, dynamic>?;
      final outputs = data['outputs'] as List?;
      if (outputs != null && outputs.isNotEmpty) {
        final firstOutput = outputs.first as Map<String, dynamic>;
        final resp = firstOutput['response'];
        if (resp is Map) rawResponse = Map<String, dynamic>.from(resp);
      }

      // Si el input provee la fecha y la imagen, preferirlos
      if (input != null) {
        try {
          final inpCreated = input['created_at'] ?? input['createdAt'];
          if (inpCreated is String) date = DateTime.parse(inpCreated);
        } catch (_) {}
      }

      // Intentar obtener materiales desde rawResponse si es lista
      final matsField = rawResponse != null ? rawResponse['materials'] : null;
      if (matsField is List) {
        mats = matsField.whereType<String>().toList();
      } else if (matsField is String) {
        // Si backend nos da un mensaje textual en lugar de lista, lo guardamos en source
        // y no como material individual; dejar mats vacío
        // (UI puede mostrar rawResponse['materials'] si es string)
      }
    } else {
      final matsField = json['materials'] ?? json['items'];
      if (matsField is List) {
        mats = matsField.whereType<String>().toList();
      }
    }

    return SearchHistory(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      imageUrl: json['query'] ?? json['imageUrl'],
      createdAt: date,
      materials: mats,
      available: json['available'] == true,
      source: json['source'] as String?,
      responseRaw: rawResponse,
    );
  }

  /// Convertir a JSON (por si necesitas enviarlo al backend)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'imageUrl': imageUrl,
      'createdAt': createdAt.toIso8601String(),
      'materials': materials,
      'available': available,
      'source': source,
      'responseRaw': responseRaw,
    };
  }
}
