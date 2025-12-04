// lib/services/session_manager.dart
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'socket_service.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/history_provider.dart';

/// SessionManager centraliza el flujo de cierre de sesión para garantizar
/// que se limpien preferencias, cachés, conexiones y estados en memoria.
class SessionManager {
  SessionManager._();
  static final SessionManager _shared = SessionManager._();
  factory SessionManager() => _shared;

  /// Realiza un cierre de sesión completo usando los providers del árbol.
  /// Si no se recibe `context`, intenta realizar operaciones independientes
  /// (p. ej. limpiar SocketService). Se captura y se ignora cualquier error
  /// para evitar excepciones durante el ciclo de vida.
  Future<void> signOut(BuildContext? context) async {
    try {
      if (context != null) {
        try {
          final auth = Provider.of<AuthProvider>(context, listen: false);
          await auth.signOut();
        } catch (_) {}

        try {
          final cart = Provider.of<CartProvider>(context, listen: false);
          await cart.clear();
        } catch (_) {}

        try {
          final history = Provider.of<HistoryProvider>(context, listen: false);
          history.clear();
        } catch (_) {}
      } else {
        // No context: at least clear socket cache and disconnect
        try {
          await SocketService().clearCache();
        } catch (_) {}
        try {
          SocketService().disconnect();
        } catch (_) {}
      }

      // Always ensure socket cache cleared and disconnected
      try {
        await SocketService().clearCache();
      } catch (_) {}
      try {
        SocketService().disconnect();
      } catch (_) {}
    } catch (_) {}
  }
}
