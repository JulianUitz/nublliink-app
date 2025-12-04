// lib/services/auth_service.dart
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import 'api_client.dart';
import 'socket_service.dart';

class AuthService {
  static const _userKey = 'app_user_v1';
  static const _tokenKey = 'auth_token_v1';
  final ApiClient _api;

  AuthService({ApiClient? api})
      : _api = api ??
            ApiClient(
              tokenProvider: () async {
                final prefs = await SharedPreferences.getInstance();
                return prefs.getString(_tokenKey);
              },
            );

  Future<UserModel?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_userKey);
    if (jsonStr == null) return null;
    try {
      final map = json.decode(jsonStr) as Map<String, dynamic>;
      return UserModel.fromJson(map);
    } catch (_) {
      try {
        // If parsing the stored user fails, attempt to refresh from the server
        return await fetchMineUser();
      } catch (_) {
        // If that also fails, return null to indicate no usable user
        return null;
      }
      // Mock sign in
    }
  }

  /// Persist a user model to SharedPreferences
  Future<void> persistUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, json.encode(user.toJson()));
  }

  Future<UserModel> signIn(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 600)); // fake latency
    // Aquí podrías llamar a una API real
    if (email == 'test@example.com' && password == '123456') {
      final user =
          UserModel(id: 'u1', name: 'Test User', email: email, isGuest: false);
      await persistUser(user);
      return user;
    }
    // Para aprendizaje: aceptar cualquier email/password distinto como error
    throw Exception('Credenciales inválidas');
  }

  Future<UserModel> signUp(String name, String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 700));
    final user = UserModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        email: email,
        isGuest: false);
    await persistUser(user);
    return user;
  }

  Future<UserModel> signInGuest() async {
    final user = UserModel(
        id: 'guest_${DateTime.now().millisecondsSinceEpoch}',
        name: 'Invitado',
        isGuest: true,
        email: '');
    await persistUser(user);
    return user;
  }

  /// Ejemplo de login contra API. Ajusta la ruta/forma de respuesta.
  /// No está conectado al resto del flujo para no romper comportamiento actual.
  Future<Map<String, dynamic>> loginRemote(
      String email, String password) async {
    final data = await _api.post('/auth/login', body: {
      'email': email,
      'password': password,
    });
    // Puedes mapear el token/usuario aquí cuando conozcas el esquema real.
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  /// Ejemplo para obtener perfil tras login si tu API lo soporta.
  Future<Map<String, dynamic>> fetchProfile() async {
    final data = await _api.get('/auth/me');
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  /// Versión tipada de /auth/me que mapea directamente a UserModel
  Future<UserModel> fetchProfileUser() async {
    final data = await _api.get('/auth/me');
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};

    // Estructura esperada:
    // { "id": 1, "name": "Juan Pérez", "email": "juan@example.com", "role": "user" }
    final idVal = map['id'];
    final id = idVal?.toString() ?? '';
    final name = map['name'] is String ? map['name'] as String : null;
    final email = map['email'] is String ? map['email'] as String : null;

    final user = UserModel(
      id: id.isEmpty ? (email ?? 'user') : id,
      name: name,
      email: email,
      isGuest: false,
    );
    await persistUser(user);
    return user;
  }

  /// Obtener información del usuario desde el endpoint GET /app/mine
  /// El token de sesión se envía automáticamente desde `ApiClient`.
  Future<UserModel> fetchMineUser() async {
    try {
      // Log request start
      // Use print here in case utils logger isn't imported by callers
      // but prefer to use Log if available elsewhere.
      print('[AuthService] GET /app/mine - starting');
      final data = await _api.get('/app/mine');
      print('[AuthService] GET /app/mine - response: ${data.runtimeType}');

      final root = data is Map<String, dynamic> ? data : <String, dynamic>{};
      final payload = root['data'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(root['data'] as Map)
          : root;

      final idVal = payload['id'] ?? payload['userId'] ?? payload['_id'];
      final id = idVal?.toString() ?? '';
      final name = payload['name'] is String ? payload['name'] as String : null;
      final email =
          payload['email'] is String ? payload['email'] as String : null;
      final phone =
          payload['phone'] is String ? payload['phone'] as String : null;
      final username =
          payload['username'] is String ? payload['username'] as String : null;
      final role = payload['role'] is String ? payload['role'] as String : null;
      final createdAt =
          payload['created_at'] as String? ?? payload['createdAt'] as String?;
      final store = payload['store'];
      final stripeCustomerId = payload['stripe_customer_id'] as String? ??
          payload['stripeCustomerId'] as String?;

      final user = UserModel(
        id: id.isEmpty ? (email ?? 'user') : id,
        name: name,
        email: email,
        phone: phone,
        username: username,
        role: role,
        createdAt: createdAt,
        store: store,
        stripeCustomerId: stripeCustomerId,
        isGuest: false,
      );
      await persistUser(user);
      print(
          '[AuthService] GET /app/mine - parsed user id=${user.id} name=${user.name}');
      return user;
    } catch (e, st) {
      print('[AuthService][ERROR] GET /app/mine failed: $e');
      print(st.toString());
      rethrow;
    }
  }

  /// Clear persisted auth and related cached state
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      await prefs.remove(_userKey);
      await prefs.remove(_tokenKey);
      await prefs.remove('socket_mode');
      await prefs.remove('socket_nearby_stores');
      await prefs.remove('socket_active_store_id');
      await prefs.remove('cached_web_stores');
      await prefs.remove('socket_last_lat');
      await prefs.remove('socket_last_lng');
    } catch (_) {}

    try {
      await SocketService().clearCache();
    } catch (_) {}
  }

  /// ¿Hay token persistido?
  Future<bool> hasToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    return token != null && token.isNotEmpty;
  }

  // ===== Implementación real según endpoints proporcionados =====

  /// Registro: POST /users
  /// body esperado:
  /// {
  ///   "name": "Juan Pérez",
  ///   "email": "juan@example.com",
  ///   "password": "123456",
  ///   "phone": "9991234567",
  ///   "username": "juanperez",
  ///   "role": "client"
  /// }
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String username,
    String role = 'client',
  }) async {
    final res = await _api.post('/users', body: {
      'name': name,
      'email': email,
      'password': password,
      'phone': phone,
      'username': username,
      'role': role,
    });

    final map = res is Map<String, dynamic> ? res : <String, dynamic>{};
    final id = _readString(map, ['id', '_id', 'userId']) ?? email;
    final user = UserModel(
      id: id,
      name: _readString(map, ['name']) ?? name,
      email: _readString(map, ['email']) ?? email,
      isGuest: false,
    );
    await persistUser(user);

    // Si el backend devolviera un token en el registro, lo guardamos
    final token = _readString(map, ['token', 'access_token', 'accessToken']);
    if (token != null && token.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    }

    return user;
  }

  /// Login: POST /auth/login { email, password }
  /// Respuesta esperada: puede incluir token y/o usuario.
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post('/auth/login', body: {
      'email': email,
      'password': password,
    });

    final map = res is Map<String, dynamic> ? res : <String, dynamic>{};

    // Guardar token si viene
    final token = _readString(map, ['token', 'access_token', 'accessToken']);
    if (token != null && token.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    }

    // Intentar leer usuario de la respuesta
    Map<String, dynamic>? userMap;
    final dynamic candidate = map['user'];
    if (candidate is Map<String, dynamic>) {
      userMap = candidate;
    }

    final id = _readString(userMap, ['id', '_id', 'userId']) ?? email;
    final name = _readString(userMap, ['name']);
    final mail = _readString(userMap, ['email']) ?? email;

    final user = UserModel(
      id: id,
      name: name,
      email: mail,
      isGuest: false,
    );

    await persistUser(user);

    // Si no vino user en la respuesta pero sí token, intenta /auth/me
    if ((userMap == null || (user.name == null && user.email == null)) &&
        (token != null && token.isNotEmpty)) {
      try {
        final prof = await fetchProfileUser();
        return prof;
      } catch (_) {
        // Ignorar y devolver lo que tengamos
      }
    }

    return user;
  }

  String? _readString(Map<String, dynamic>? map, List<String> keys) {
    if (map == null) return null;
    for (final k in keys) {
      final v = map[k];
      if (v is String && v.isNotEmpty) return v;
    }
    return null;
  }
}
