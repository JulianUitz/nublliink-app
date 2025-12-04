// lib/services/network_service_web.dart
import 'dart:async';
import 'dart:html' as html;

/// Web implementation: use `window.navigator.onLine` and listen to online/offline
/// events. This avoids importing `dart:io` on web builds.
class NetworkService {
  NetworkService._internal();
  static final NetworkService _instance = NetworkService._internal();
  factory NetworkService() => _instance;

  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  bool _isOnline = true;

  bool get isOnline => _isOnline;
  Stream<bool> get onStatusChange => _ctrl.stream;

  Future<void> initialize({int intervalSeconds = 5}) async {
    try {
      _isOnline = html.window.navigator.onLine ?? true;
    } catch (_) {
      _isOnline = true;
    }
    // Emit initial state
    _ctrl.add(_isOnline);

    // Listen to browser online/offline events
    html.window.onOnline.listen((_) => _update(true));
    html.window.onOffline.listen((_) => _update(false));
  }

  Future<void> dispose() async {
    await _ctrl.close();
  }

  Future<void> checkNow() async {
    final online = html.window.navigator.onLine ?? false;
    _update(online);
  }

  void _update(bool online) {
    if (online != _isOnline) {
      _isOnline = online;
      _ctrl.add(_isOnline);
    }
  }
}
