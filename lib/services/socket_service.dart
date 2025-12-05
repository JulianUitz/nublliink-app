import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';
// session_manager not required here; leave session handling to Auth/UI layers
import 'network_service.dart';

/// SocketService simple y singleton. Expone un stream broadcast para eventos
/// `modeChange` que otras pantallas pueden escuchar.
class SocketService {
  // Singleton
  static final SocketService _shared = SocketService._internal();
  factory SocketService() => _shared;
  SocketService._internal();

  IO.Socket? socket;
  bool _handlersAttached = false;
  bool _connecting = false;
  Timer? _heartbeatTimer;
  Timer? _tokenPollTimer;
  Timer? _manualReconnectTimer;
  int _reconnectAttempt = 0;
  StreamSubscription<bool>? _networkSub;

  // Stream controller para modeChange
  final StreamController<dynamic> _modeChangeController =
      StreamController<dynamic>.broadcast();
  Stream<dynamic> get onModeChange => _modeChangeController.stream;

  // Cache local en memoria para acceder rápido
  String? _lastMode;
  List<Map<String, dynamic>> _lastNearbyStores = [];
  double? _lastUserLat;
  double? _lastUserLng;
  int? _lastActiveStoreId;

  String? get lastMode => _lastMode;
  List<Map<String, dynamic>> get lastNearbyStores => _lastNearbyStores;
  double? get lastUserLat => _lastUserLat;
  double? get lastUserLng => _lastUserLng;
  int? get lastActiveStoreId => _lastActiveStoreId;

  Future<void> connect() async {
    // Log and guard
    print('[SocketService] connect() called, current connected=' +
        ((socket != null && socket!.connected) ? 'true' : 'false'));

    if (_connecting) {
      print('[SocketService] connect() already in progress, skipping');
      return;
    }

    _connecting = true;
    IO.Socket? s;
    try {
      // If already connected, nothing to do
      if (socket != null && socket!.connected) return;

      // Dispose stale socket instances to ensure fresh manager/socket
      if (socket != null && !socket!.connected) {
        try {
          print('[SocketService] disposing previous socket before recreate');
          socket!.off('modeChange');
        } catch (_) {}
        try {
          socket!.disconnect();
        } catch (_) {}
        try {
          socket!.dispose();
        } catch (_) {}
        socket = null;
        _handlersAttached = false;
      }

      // Read token from prefs and wait briefly if needed
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_v1') ?? '';
      print(
          '[SocketService] initializing socket with token present=${token.isNotEmpty}');

      String effectiveToken = token;
      if (effectiveToken.isEmpty) {
        final waitUntil = DateTime.now().add(const Duration(seconds: 5));
        while (effectiveToken.isEmpty && DateTime.now().isBefore(waitUntil)) {
          await Future.delayed(const Duration(milliseconds: 300));
          try {
            final p2 = await SharedPreferences.getInstance();
            effectiveToken = p2.getString('auth_token_v1') ?? '';
            if (effectiveToken.isNotEmpty) break;
          } catch (_) {}
        }
        if (effectiveToken.isEmpty) {
          _startTokenPoll();
          print('[SocketService] no token found; started token poll');
          return;
        }
      }

      final Map<String, dynamic> opts = {
        'transports': ['websocket'],
        'autoConnect': false,
        'forceNew': true,
        'auth': {'token': effectiveToken},
        'query': {'token': effectiveToken},
        'reconnection': true,
        'reconnectionAttempts': 0,
        'reconnectionDelay': 2000,
        'extraHeaders': effectiveToken.isNotEmpty
            ? {'Authorization': 'Bearer $effectiveToken'}
            : {}
      };

      s = IO.io('https://lookappapi.onrender.com', opts);
      socket = s;

      // Network listener
      try {
        _networkSub ??= NetworkService().onStatusChange.listen((online) {
          if (online) {
            print(
                '[SocketService] network became online, scheduling reconnect');
            _scheduleManualReconnect();
          }
        });
      } catch (_) {}

      if (!_handlersAttached) {
        _handlersAttached = true;

        socket!.onConnect((_) async {
          print('Conectado: ${socket!.id}');
          print('Listo para enviar ubicaciones dinámicas');
          try {
            if (_lastUserLat != null && _lastUserLng != null) {
              socket!.emit(
                  'userLocation', {'lat': _lastUserLat, 'lng': _lastUserLng});
              print(
                  'Emitido cached location on connect: lat=${_lastUserLat}, lng=${_lastUserLng}');
            } else {
              try {
                final sp = await SharedPreferences.getInstance();
                final lat = sp.getDouble('socket_last_lat');
                final lng = sp.getDouble('socket_last_lng');
                if (lat != null && lng != null) {
                  socket!.emit('userLocation', {'lat': lat, 'lng': lng});
                  print(
                      'Emitido cached prefs location on connect: lat=$lat, lng=$lng');
                }
              } catch (_) {}
            }
          } catch (e) {
            print('[SocketService] error emitting cached location: $e');
          }
        });

        socket!.on('connect_error', (err) {
          try {
            print('[SocketService] connect_error: ${err.runtimeType} -> $err');
            final s = err is Map
                ? (err['message'] ?? err.toString())
                : err.toString();
            if (s != null && s.toString().toLowerCase().contains('unauthor')) {
              print(
                  '[SocketService] connect_error indicates unauthorized token');
              _scheduleManualReconnect();
            }
          } catch (e) {
            print('[SocketService] connect_error (logging failed): $e');
          }
        });

        socket!.on('error', (err) {
          print('[SocketService] socket.error: $err');
        });

        socket!.on('reconnect', (attempt) {
          print('[SocketService] reconnected after attempt: $attempt');
        });

        socket!.on('reconnect_attempt', (attempt) {
          print('[SocketService] reconnect_attempt: $attempt');
        });

        socket!.on('connect_timeout', (t) {
          print('[SocketService] connect_timeout: $t');
        });

        socket!.onDisconnect((_) {
          print('Socket desconectado');
          try {
            _heartbeatTimer?.cancel();
            _heartbeatTimer = null;
          } catch (_) {}
        });

        socket!.on('modeChange', (data) {
          print('Respuesta modeChange: $data');
          try {
            _modeChangeController.add(data);
            _processAndCacheModePayload(data);
          } catch (_) {}
        });
      }

      try {
        socket!.connect();
        try {
          _startHeartbeat();
        } catch (_) {}
      } catch (e) {
        print('[SocketService] error calling socket.connect(): $e');
        _scheduleManualReconnect();
      }
    } on Exception catch (e) {
      print('[SocketService] connect() failed: $e');
    } catch (e) {
      print('[SocketService] unexpected error in connect(): $e');
    } finally {
      _connecting = false;
    }
  }

  Future<void> _processAndCacheModePayload(dynamic raw) async {
    try {
      dynamic payload = raw;
      if (payload is String) {
        try {
          payload = json.decode(payload);
        } catch (_) {}
      }

      if (payload is List && payload.isNotEmpty) payload = payload[0];
      if (payload is! Map) return;

      // Buscar posibles claves que indiquen el modo
      String? mode;
      if (payload.containsKey('mode')) mode = payload['mode']?.toString();
      if (mode == null && payload.containsKey('type'))
        mode = payload['type']?.toString();

      // Normalizar
      if (mode != null) mode = mode.toLowerCase();

      // Extraer tiendas cercanas si vienen en el payload
      List<Map<String, dynamic>> nearby = [];
      if (payload.containsKey('stores') && payload['stores'] is List) {
        for (var s in payload['stores']) {
          if (s is Map) {
            try {
              nearby.add(Map<String, dynamic>.from(s));
            } catch (_) {}
          }
        }
      }

      // Intentar extraer un store activo si viene en payload
      int? activeStoreId;
      try {
        if (payload.containsKey('store_id')) {
          final v = payload['store_id'];
          if (v is num)
            activeStoreId = v.toInt();
          else if (v is String) activeStoreId = int.tryParse(v);
        } else if (payload.containsKey('store') && payload['store'] is Map) {
          final s = Map<String, dynamic>.from(payload['store']);
          final idv = s['id'] ?? s['store_id'];
          if (idv is num)
            activeStoreId = idv.toInt();
          else if (idv is String) activeStoreId = int.tryParse(idv);
        }
      } catch (_) {}

      // Guardar en memoria y en SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      if (mode != null) {
        _lastMode = mode;
        await prefs.setString('socket_mode', mode);
        print('[SocketService] cached mode=$mode');
      }

      if (nearby.isNotEmpty) {
        _lastNearbyStores = nearby;
        await prefs.setString('socket_nearby_stores', json.encode(nearby));
        print('[SocketService] cached ${nearby.length} nearby stores');
      }

      if (activeStoreId != null) {
        _lastActiveStoreId = activeStoreId;
        await prefs.setInt('socket_active_store_id', activeStoreId);
        print('[SocketService] cached activeStoreId=$activeStoreId');
      }
    } catch (e) {
      print('[SocketService] error caching mode payload: $e');
    }
  }

  /// Recupera el modo almacenado en SharedPreferences (si existe)
  Future<String?> getCachedMode() async {
    if (_lastMode != null) return _lastMode;
    try {
      final prefs = await SharedPreferences.getInstance();
      final m = prefs.getString('socket_mode');
      _lastMode = m;
      return m;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getCachedNearbyStores() async {
    if (_lastNearbyStores.isNotEmpty) return _lastNearbyStores;
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString('socket_nearby_stores');
      if (s != null) {
        final decoded = json.decode(s);
        if (decoded is List) {
          _lastNearbyStores = decoded
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    return _lastNearbyStores;
  }

  /// Recupera el id de tienda activa si está cacheado
  Future<int?> getCachedActiveStoreId() async {
    if (_lastActiveStoreId != null) return _lastActiveStoreId;
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getInt('socket_active_store_id');
      _lastActiveStoreId = v;
      return v;
    } catch (_) {}
    return null;
  }

  void emitUserLocation({required double lat, required double lng}) {
    // Cache immediately so connect()'s onConnect can read it
    cacheLastUserLocation(lat, lng);

    () async {
      if (socket != null && socket!.connected) {
        try {
          socket!.emit('userLocation', {'lat': lat, 'lng': lng});
          print('Ubicación enviada: lat=$lat, lng=$lng');
          return;
        } catch (_) {}
      }

      print(
          '[SocketService] emitUserLocation: socket not connected, attempting connect()');
      try {
        await connect();
      } catch (_) {}

      // Wait until connected (short polling with timeout)
      final timeout = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(timeout)) {
        try {
          if (socket != null && socket!.connected) {
            socket!.emit('userLocation', {'lat': lat, 'lng': lng});
            print('Ubicación enviada (after connect): lat=$lat, lng=$lng');
            return;
          }
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 500));
      }

      print('No se pudo enviar ubicación tras reintentos');
    }();
  }

  void _startHeartbeat() {
    try {
      _heartbeatTimer?.cancel();
      // Heartbeat every 25 seconds
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        try {
          if (socket != null && socket!.connected) {
            socket!.emit('heartbeat', {'ts': DateTime.now().toIso8601String()});
            if (kDebugMode) print('[SocketService] heartbeat emitted');
          }
        } catch (e) {
          print('[SocketService] heartbeat error: $e');
        }
      });
    } catch (e) {
      print('[SocketService] startHeartbeat failed: $e');
    }
  }

  /// Force refresh token (optionally provided) and reconnect the socket.
  /// If [newToken] is provided it will be persisted to SharedPreferences.
  Future<void> refreshTokenAndReconnect({String? newToken}) async {
    try {
      if (newToken != null && newToken.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token_v1', newToken);
      }
    } catch (_) {}
    try {
      // Cancel any pending manual reconnect/backoff and token poll so we
      // attempt immediately.
      try {
        _manualReconnectTimer?.cancel();
        _manualReconnectTimer = null;
      } catch (_) {}
      try {
        _cancelTokenPoll();
      } catch (_) {}
      _reconnectAttempt = 0;
      _connecting = false;

      // Disconnect and clear handlers to force re-init with new token
      try {
        socket?.disconnect();
      } catch (_) {}
      try {
        socket?.dispose();
      } catch (_) {}
      socket = null;
      _handlersAttached = false;
    } catch (_) {}

    // Start a fresh connect immediately
    await connect();
  }

  void _startTokenPoll() {
    try {
      _tokenPollTimer?.cancel();
      _tokenPollTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
        try {
          final prefs = await SharedPreferences.getInstance();
          final t = prefs.getString('auth_token_v1') ?? '';
          if (t.isNotEmpty) {
            _tokenPollTimer?.cancel();
            _tokenPollTimer = null;
            print('[SocketService] token detected by poll, reconnecting');
            await refreshTokenAndReconnect();
          }
        } catch (e) {
          // ignore
        }
      });
    } catch (e) {
      print('[SocketService] startTokenPoll failed: $e');
    }
  }

  void _cancelTokenPoll() {
    try {
      _tokenPollTimer?.cancel();
      _tokenPollTimer = null;
    } catch (_) {}
  }

  void _scheduleManualReconnect() {
    try {
      _manualReconnectTimer?.cancel();
      final delayMs = min(30000, (pow(2, _reconnectAttempt) * 1000).toInt());
      final d = Duration(milliseconds: delayMs > 0 ? delayMs : 1000);
      _reconnectAttempt = (_reconnectAttempt + 1);
      print(
          '[SocketService] scheduling manual reconnect in ${d.inSeconds}s (attempt=$_reconnectAttempt)');
      _manualReconnectTimer = Timer(d, () => _attemptManualReconnect());
    } catch (e) {
      print('[SocketService] scheduleManualReconnect failed: $e');
    }
  }

  Future<void> _attemptManualReconnect() async {
    try {
      if (socket != null && socket!.connected) return;
      print('[SocketService] manual reconnect attempt #$_reconnectAttempt');
      await refreshTokenAndReconnect();
    } catch (e) {
      print('[SocketService] manual reconnect failed: $e');
      _scheduleManualReconnect();
    }
  }

  // Guardar última ubicación en memoria y en prefs (para que otras pantallas la lean)
  Future<void> cacheLastUserLocation(double lat, double lng) async {
    try {
      _lastUserLat = lat;
      _lastUserLng = lng;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('socket_last_lat', lat);
      await prefs.setDouble('socket_last_lng', lng);
      if (kDebugMode) print('[SocketService] cached user location: $lat,$lng');
    } catch (e) {
      print('[SocketService] error caching user location: $e');
    }
  }

  /// Recupera la última ubicación del usuario desde memoria o SharedPreferences
  Future<Map<String, double>?> getCachedUserLocation() async {
    if (_lastUserLat != null && _lastUserLng != null) {
      return {'lat': _lastUserLat!, 'lng': _lastUserLng!};
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final lat = prefs.getDouble('socket_last_lat');
      final lng = prefs.getDouble('socket_last_lng');
      if (lat != null && lng != null) {
        _lastUserLat = lat;
        _lastUserLng = lng;
        return {'lat': lat, 'lng': lng};
      }
    } catch (_) {}
    return null;
  }

  void disconnect() {
    try {
      if (socket != null) {
        try {
          socket!.off('modeChange');
        } catch (_) {}
        try {
          socket!.off('connect');
        } catch (_) {}
        try {
          socket!.disconnect();
        } catch (_) {}
        try {
          socket!.dispose();
        } catch (_) {}
      }
    } catch (_) {}
    socket = null;
    _handlersAttached = false;
    try {
      _cancelTokenPoll();
    } catch (_) {}
    try {
      _manualReconnectTimer?.cancel();
      _manualReconnectTimer = null;
      _reconnectAttempt = 0;
    } catch (_) {}
    try {
      _networkSub?.cancel();
      _networkSub = null;
    } catch (_) {}
  }

  /// Limpia la caché en memoria y en SharedPreferences relacionada con el
  /// estado del socket (modo, tiendas cercanas, ubicación, store activo).
  Future<void> clearCache() async {
    try {
      _lastMode = null;
      _lastNearbyStores = [];
      _lastUserLat = null;
      _lastUserLng = null;
      _lastActiveStoreId = null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('socket_mode');
      await prefs.remove('socket_nearby_stores');
      await prefs.remove('socket_active_store_id');
      await prefs.remove('socket_last_lat');
      await prefs.remove('socket_last_lng');

      if (kDebugMode) print('[SocketService] cleared cached socket data');
    } catch (e) {
      print('[SocketService] error clearing cache: $e');
    }
  }

  void dispose() {
    _modeChangeController.close();
    disconnect();
  }
}
