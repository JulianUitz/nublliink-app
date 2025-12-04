// lib/services/api_client_factory.dart

import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';

/// Factory para crear instancias de ApiClient con token provider configurado.
/// Centraliza la lógica de obtención del token desde SharedPreferences.
class ApiClientFactory {
  static const _tokenKey = 'auth_token_v1';

  /// Crea un ApiClient con token provider automático.
  /// Lee el token de SharedPreferences y lo añade al header Authorization.
  static ApiClient createWithAuth() {
    return ApiClient(
      tokenProvider: () async {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString(_tokenKey);
      },
    );
  }

  /// Crea un ApiClient sin autenticación (para endpoints públicos).
  static ApiClient createPublic() {
    return ApiClient();
  }
}
