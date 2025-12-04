// lib/services/network_service_io.dart
import 'dart:async';
import 'dart:io';

/// Servicio sencillo que verifica conectividad a Internet mediante
/// `InternetAddress.lookup` y expone un stream broadcast con el estado.
class NetworkService {
  NetworkService._internal();
  static final NetworkService _instance = NetworkService._internal();
  factory NetworkService() => _instance;

  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  Timer? _timer;
  bool _isOnline = true;

  bool get isOnline => _isOnline;
  Stream<bool> get onStatusChange => _ctrl.stream;

  /// Inicializa la comprobación periódica. Llamar antes de usar el servicio.
  Future<void> initialize({int intervalSeconds = 5}) async {
    await checkNow();
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: intervalSeconds), (_) async {
      await checkNow();
    });
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _ctrl.close();
  }

  /// Verifica si hay conectividad intentando resolver un dominio público.
  Future<void> checkNow() async {
    try {
      final result = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 4));
      final online = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      if (online != _isOnline) {
        _isOnline = online;
        _ctrl.add(_isOnline);
      }
    } catch (_) {
      if (_isOnline) {
        _isOnline = false;
        _ctrl.add(false);
      }
    }
  }
}
