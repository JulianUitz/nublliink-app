// lib/services/api_exception.dart

/// Excepción base de API para normalizar errores HTTP.
class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final Object? body;

  ApiException({this.statusCode, required this.message, this.body});

  @override
  String toString() =>
      'ApiException(statusCode: ${statusCode ?? '-'}, message: $message, body: $body)';
}
