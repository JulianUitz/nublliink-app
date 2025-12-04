// lib/services/analyze_service.dart
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import 'package:nubliink/utils/image_utils.dart';
import 'api_client.dart';
import 'api_client_factory.dart';

/// Servicio para análisis de imágenes con IA.
/// IMPORTANTE: Requiere autenticación (token JWT en header Authorization).
class AnalyzeService {
  AnalyzeService({ApiClient? api})
      : _api = api ?? ApiClientFactory.createWithAuth();

  final ApiClient _api;

  /// Sube una foto al endpoint POST /analyze/photo.
  /// [imageFile] es el XFile obtenido de image_picker.
  /// Retorna un Map con los datos de respuesta (message, fileName, etc.).
  Future<Map<String, dynamic>> uploadPhoto(XFile imageFile,
      {int? storeId, double? lat, double? lng}) async {
    if (kDebugMode) {
      // ignore: avoid_print
      print('[AnalyzeService] Uploading photo: ${imageFile.name}');
    }

    // Leer bytes (funciona en web y móvil)
    final originalBytes = await imageFile.readAsBytes();

    // Comprimir para acelerar la subida (JPEG ~80, máx ancho 1280)
    final compressedBytes = await compressImageBytes(
      originalBytes,
      targetMaxWidth: 1280,
      jpegQuality: 80,
    );

    // Detectar MIME usando cabecera de bytes (más confiable que extensión)
    final detectedMime =
        lookupMimeType(imageFile.name, headerBytes: compressedBytes) ??
            'image/jpeg';
    final parts = detectedMime.split('/');
    final mediaType = parts.length == 2
        ? MediaType(parts[0], parts[1])
        : MediaType('image', 'jpeg');

    // Si re-encodeamos a JPEG, asegurar extensión .jpg
    String uploadName = imageFile.name;
    if (mediaType.type == 'image' && mediaType.subtype == 'jpeg') {
      if (!uploadName.toLowerCase().endsWith('.jpg') &&
          !uploadName.toLowerCase().endsWith('.jpeg')) {
        uploadName = uploadName.replaceAll(RegExp(r'\.[^.]*$'), '.jpg');
      }
    }

    if (kDebugMode) {
      // ignore: avoid_print
      print(
          '[AnalyzeService] Original: ${originalBytes.length} bytes, Compressed: ${compressedBytes.length} bytes');
    }

    // Agregar campos adicionales (por ejemplo store_id, lat, lng) si aplica
    final fields = <String, String>{};
    if (storeId != null) fields['store_id'] = storeId.toString();
    if (lat != null) fields['lat'] = lat.toString();
    if (lng != null) fields['lng'] = lng.toString();

    var data = await _api.uploadFileBytes(
      '/analyze/photo',
      fileFieldName: 'image',
      fileBytes: compressedBytes,
      fileName: uploadName,
      contentType: mediaType,
      fields: fields.isEmpty ? null : fields,
    );

    if (kDebugMode) {
      // ignore: avoid_print
      print('[AnalyzeService] Response: $data');
    }

    // Normalize responses coming from 'store' mode so the UI flow that
    // expects stores with nested products works the same as in general mode.
    if (data is Map<String, dynamic> &&
        data['mode'] == 'store' &&
        data['stores'] is List) {
      try {
        final List orig = data['stores'] as List;
        final List<Map<String, dynamic>> mapped = [];
        for (final s in orig) {
          if (s is! Map) continue;
          final m = Map<String, dynamic>.from(s);

          // Build product entry from the store-mode item.
          final product = <String, dynamic>{
            // backend product id might be in 'id' or 'product_id'
            'id': m['id'] ?? m['product_id'],
            'name': m['name'] ?? m['product_name'] ?? '',
            'price': m['price'],
            'stock': m['stock'] ?? m['quantity'],
          };

          // Build a store wrapper. Prefer the provided storeId (we pass it
          // from ScanView when in store mode). Fallback to any id in the
          // payload if available.
          final storeMap = <String, dynamic>{
            'id': storeId ?? m['store_id'] ?? m['storeId'] ?? null,
            'business_name': m['business_name'] ?? m['store_name'] ?? '',
            'address': m['address'] ?? '',
            'latitude': m['latitude'],
            'longitude': m['longitude'],
            'products': [product],
          };

          mapped.add(storeMap);
        }
        // Replace stores with normalized structure
        data = Map<String, dynamic>.from(data);
        data['stores'] = mapped;
      } catch (_) {
        // ignore mapping errors and return original data
      }
    }

    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }
}
