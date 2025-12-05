// lib/providers/auth_provider.dart
import 'package:flutter/foundation.dart';
import 'package:nubliink/utils/logger.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/socket_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated, loading }

class AuthProvider extends ChangeNotifier {
  final AuthService _service = AuthService();

  UserModel? user;
  AuthStatus status = AuthStatus.unknown;
  String? lastError;

  AuthProvider() {
    tryAutoLogin();
  }

  Future<void> tryAutoLogin() async {
    status = AuthStatus.loading;
    notifyListeners();
    try {
      user = await _service.getCurrentUser();
      if (user == null) {
        // Si no hay usuario persistido pero sí token, intenta /auth/me
        if (await _service.hasToken()) {
          try {
            user = await _service.fetchProfileUser();
          } catch (e) {
            // Token inválido/expirado o problema en el endpoint: limpiar sesión
            try {
              await _service.clear();
            } catch (_) {}
            user = null;
          }
        }
      }

      status =
          user == null ? AuthStatus.unauthenticated : AuthStatus.authenticated;
      // If we recovered a valid user/token on startup, ensure socket connects
      if (status == AuthStatus.authenticated) {
        try {
          SocketService().connect();
        } catch (_) {}
      }
    } catch (e) {
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> signIn(String email, String password) async {
    status = AuthStatus.loading;
    notifyListeners();
    try {
      user = await _service.login(email: email, password: password);
      // Ensure realtime socket connection is (re)established after login
      try {
        await SocketService().refreshTokenAndReconnect();
      } catch (_) {}
      status = AuthStatus.authenticated;
      lastError = null;
      notifyListeners();
      return true;
    } catch (e) {
      lastError = e.toString();
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUp(String name, String email, String password) async {
    status = AuthStatus.loading;
    notifyListeners();
    try {
      // Fallback simple: derivar username y usar teléfono vacío si UI antigua llama este método
      final derivedUsername =
          email.contains('@') ? email.split('@').first : email;
      user = await _service.register(
        name: name,
        email: email,
        password: password,
        phone: '',
        username: derivedUsername,
        role: 'client',
      );
      status = AuthStatus.authenticated;
      // Ensure realtime socket connection is established after registration
      try {
        await SocketService().refreshTokenAndReconnect();
      } catch (_) {}
      lastError = null;
      notifyListeners();
      return true;
    } catch (e) {
      lastError = e.toString();
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUpFull({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String username,
    String role = 'client',
  }) async {
    status = AuthStatus.loading;
    notifyListeners();
    try {
      user = await _service.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        username: username,
        role: role,
      );
      status = AuthStatus.authenticated;
      // Ensure realtime socket connection is established after registration
      try {
        await SocketService().refreshTokenAndReconnect();
      } catch (_) {}
      lastError = null;
      notifyListeners();
      return true;
    } catch (e) {
      lastError = e.toString();
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  // Guest sign-in removed: the app requires authenticated users.

  Future<void> signOut() async {
    status = AuthStatus.loading;
    notifyListeners();
    await _service.clear();
    // Ensure realtime connections and cached socket state are cleaned
    try {
      SocketService().disconnect();
    } catch (_) {}
    user = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// Refresh user info from the /app/mine endpoint and persist locally.
  Future<void> refreshMine() async {
    try {
      Log.d('AuthProvider', 'refreshMine: calling /app/mine');
      final updated = await _service.fetchMineUser();
      Log.d('AuthProvider', 'refreshMine: received user id=${updated.id}');
      user = updated;
      status = AuthStatus.authenticated;
      notifyListeners();
    } catch (e, st) {
      Log.e('AuthProvider', e, st);
      rethrow;
    }
  }

  bool get isLoggedIn => user != null;
  bool get isGuest => false;
}
