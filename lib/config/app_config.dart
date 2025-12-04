// lib/config/app_config.dart
/// Configuración de la app y endpoints.
/// Usa --dart-define=API_BASE_URL=... para sobreescribir en build/run.
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://lookappapi.onrender.com/',
  );

  /// Timeout por defecto para requests en milisegundos (2 minutos).
  static const int requestTimeoutMs = 120000; // 120s para uploads y cold starts
}
