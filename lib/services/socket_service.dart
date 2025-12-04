import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:shared_preferences/shared_preferences.dart';

/// SocketService simple y singleton. Expone un stream broadcast para eventos
/// `modeChange` que otras pantallas pueden escuchar.
class SocketService {
  // Singleton
  static final SocketService _shared = SocketService._internal();
  factory SocketService() => _shared;
  SocketService._internal();

  IO.Socket? socket;
  bool _handlersAttached = false;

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
    print('[SocketService] connect() called, current connected=' +
        ((socket != null && socket!.connected) ? 'true' : 'false'));
    // If we already have a socket instance but it's disconnected, try to reuse it
    if (socket != null) {
      if (socket!.connected) return;
      try {
        print(
            '[SocketService] existing socket found, calling socket.connect()');
        socket!.connect();
        return;
      } catch (e) {
        print('[SocketService] error calling socket.connect(): $e');
        // fallthrough to create a new socket
      }
    }

    // Try to include token in query params if available so server can
    // authenticate socket connections when required. This also enables
    // reconnection attempts and logs useful events for debugging.
    IO.Socket? s;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token_v1') ?? '';
      print(
          '[SocketService] initializing socket with token present=${token.isNotEmpty}');

      final Map<String, dynamic> opts = {
        'transports': ['websocket', 'polling'],
        'autoConnect': true,
        'query': {'token': token},
        'reconnection': true,
        'reconnectionAttempts': 0, // 0 = infinite
        'reconnectionDelay': 2000,
        'extraHeaders':
            token.isNotEmpty ? {'Authorization': 'Bearer $token'} : {}
      };

      try {
        s = IO.io('https://lookappapi.onrender.com', opts);
        socket = s;

        if (!_handlersAttached) {
          _handlersAttached = true;

          socket!.onConnect((_) async {
            print('Conectado: ${socket!.id}');
            print('Listo para enviar ubicaciones dinámicas');
            // If we have a cached last location, emit it once connected
            try {
              if (_lastUserLat != null && _lastUserLng != null) {
                socket!.emit('userLocation', {
                  'lat': _lastUserLat,
                  'lng': _lastUserLng,
                });
                print(
                    'Emitido cached location on connect: lat=${_lastUserLat}, lng=${_lastUserLng}');
              } else {
                // Also attempt to read from prefs if available
                try {
                  final prefs = await SharedPreferences.getInstance();
                  final lat = prefs.getDouble('socket_last_lat');
                  final lng = prefs.getDouble('socket_last_lng');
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
            print('[SocketService] connect_error: $err');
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
          });

          // Register the modeChange handler (keeps previous behavior)
          socket!.on('modeChange', (data) {
            print('Respuesta modeChange: $data');
            try {
              _modeChangeController.add(data);
              _processAndCacheModePayload(data);
            } catch (_) {}
          });
        }
      } catch (e) {
        print('[SocketService] error creating socket: $e');
      }
    } catch (e) {
      print('[SocketService] connect() failed: $e');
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
