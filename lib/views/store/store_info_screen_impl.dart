// lib/views/store/store_info_screen_impl.dart

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'; // Para kDebugMode
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter/gestures.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

// Asegúrate de que estas rutas coincidan con tu proyecto
import '../../models/store_info.dart';
import '../../services/store_service.dart';
import '../../services/api_client_factory.dart';
import '../../services/socket_service.dart';
import '../../main.dart';

class StoreInfoScreen extends StatefulWidget {
  final String? storeId;
  const StoreInfoScreen({super.key, this.storeId});

  @override
  State<StoreInfoScreen> createState() => _StoreInfoScreenState();
}

class _StoreInfoScreenState extends State<StoreInfoScreen> {
  // Colores consistentes con el resto de tu App Premium
  static const primary = Color(0xFF4338CA);
  static const textMain = Color(0xFF1F2937);
  static const textMuted = Color(0xFF9CA3AF);
  static const surfaceColor = Color(0xFFF9FAFB);

  final StoreService _storeService = StoreService();

  bool _isLoading = false;
  String? _errorMessage;
  StoreInfo? _storeInfo;
  StreamSubscription<dynamic>? _modeSub;
  Timer? _refreshTimer;
  static const Duration _refreshInterval = Duration(seconds: 30);

  // Variables para Mapa General
  String? _socketMode;
  List<Map<String, dynamic>> _nearbyStores = [];
  final Completer<GoogleMapController> _mapController = Completer();
  Set<Marker> _markers = {};
  LatLng? _userLatLng;

  // Variables para Perfil de Tienda
  Map<String, dynamic>? _detailNode;
  bool _isVerified = false;

  @override
  void initState() {
    super.initState();
    _setupSocket();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.storeId != null) {
        _loadStoreInfoById(widget.storeId!);
      } else {
        _loadDefaultStore();
      }

      // Iniciar refresco periódico si la sesión está activa
      _startAutoRefresh();
    });
  }

  void _setupSocket() {
    try {
      SocketService().connect();
      _modeSub = SocketService().onModeChange.listen(_handleSocketPayload);

      // Cargar datos cacheados para respuesta rápida
      SocketService().getCachedMode().then((m) {
        if (mounted && m != null) setState(() => _socketMode = m);
      });
      SocketService().getCachedNearbyStores().then((s) {
        if (mounted && s.isNotEmpty) setState(() => _nearbyStores = s);
      });
      SocketService().getCachedUserLocation().then((loc) {
        if (loc != null && mounted) {
          setState(() => _userLatLng = LatLng(loc['lat']!, loc['lng']!));
        }
      });
    } catch (e) {
      debugPrint('[STORE] socket subscribe error: $e');
    }
  }

  @override
  void dispose() {
    _modeSub?.cancel();
    _stopAutoRefresh();
    super.dispose();
  }

  void _startAutoRefresh() {
    // Cancel any existing timer
    _refreshTimer?.cancel();

    // Start periodic timer that only fetches while user session active
    _refreshTimer = Timer.periodic(_refreshInterval, (timer) async {
      if (!mounted) return timer.cancel();

      try {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (!auth.isLoggedIn) return;

        // Determine which store id to refresh
        String? id = widget.storeId;
        if (id == null) {
          final active = SocketService().lastActiveStoreId;
          if (active != null) id = active.toString();
        }
        if (id == null) return;

        // Avoid overlapping loads
        if (_isLoading) return;

        await _loadStoreInfoById(id);
      } catch (_) {}
    });
  }

  void _stopAutoRefresh() {
    try {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    } catch (_) {}
  }

  // --- LÓGICA DE PARSEO ---
  void _parseRawData(dynamic raw) {
    if (raw == null) return;
    try {
      final decoded = (raw is String) ? json.decode(raw) : raw;
      Map<String, dynamic>? targetNode;

      if (decoded is Map) {
        if (decoded.containsKey('stores') &&
            decoded['stores'] is List &&
            (decoded['stores'] as List).isNotEmpty) {
          targetNode = Map<String, dynamic>.from(decoded['stores'][0]);
        } else if (decoded.containsKey('data') && decoded['data'] is Map) {
          targetNode = Map<String, dynamic>.from(decoded['data']);
        } else if (decoded.containsKey('store') && decoded['store'] is Map) {
          targetNode = Map<String, dynamic>.from(decoded['store']);
        } else {
          targetNode = Map<String, dynamic>.from(decoded);
        }
      }

      if (targetNode != null) {
        setState(() {
          _detailNode = targetNode;
          _isVerified = targetNode?['is_verified'] == true;
        });
      }
    } catch (e) {
      debugPrint("[STORE UI] Error parsing raw extra data: $e");
    }
  }

  String _getData(String? modelValue, String key, {String fallback = '-'}) {
    if (modelValue != null && modelValue.isNotEmpty && modelValue != '-') {
      return modelValue;
    }
    if (_detailNode != null && _detailNode![key] != null) {
      final val = _detailNode![key].toString();
      if (val.isNotEmpty && val != 'null') return val;
    }
    return fallback;
  }

  Future<void> _loadDefaultStore() async => await _loadStoreInfoById('25');

  Future<void> _loadStoreInfoById(String id) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      dynamic raw;
      try {
        raw = await ApiClientFactory.createWithAuth().get('/app/store/$id');
      } catch (_) {
        raw = null;
      }

      if (raw != null && mounted) {
        _parseRawData(raw);
      }

      try {
        final store = await _storeService.fetchStoreById(id);
        if (mounted) setState(() => _storeInfo = store);
      } catch (e) {
        debugPrint('[STORE] fetch err: $e');
      }
    } catch (e) {
      if (mounted)
        setState(() => _errorMessage = 'No se pudo cargar la información.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSocketPayload(dynamic data) async {
    dynamic payload = data;
    if (payload is String) {
      try {
        payload = json.decode(payload);
      } catch (_) {}
    }
    if (payload is List && payload.isNotEmpty) payload = payload[0];
    if (payload is! Map) return;

    _parseRawData(payload);

    // A veces el payload incluye un nodo 'store' que viene como Map o String.
    // Forzamos la extracción explícita para poblar tanto `_detailNode` como
    // `_storeInfo`, así la UI del perfil muestra la información.
    try {
      dynamic storeNode = payload['store'] ?? payload['store_info'];
      if (storeNode is String) {
        try {
          storeNode = json.decode(storeNode);
        } catch (_) {}
      }
      if (storeNode is List && storeNode.isNotEmpty) storeNode = storeNode[0];
      if (storeNode is Map) {
        final map = Map<String, dynamic>.from(storeNode);
        debugPrint(
            '[STORE UI] extracted store node from socket: ${map['business_name'] ?? map['name'] ?? map['id']}');
        // Imprimir el contenido completo para diagnóstico
        try {
          debugPrint('[STORE UI] full store node: ${json.encode(map)}');
        } catch (_) {}

        if (mounted) {
          setState(() {
            _detailNode = map;
            try {
              _storeInfo = StoreInfo.fromJson(map);
            } catch (e) {
              _storeInfo = null;
              debugPrint('[STORE UI] StoreInfo.fromJson failed: $e');
            }
          });
        }

        // Después del setState, imprimir el model parseado (si aplica)
        try {
          if (_storeInfo != null)
            debugPrint(
                '[STORE UI] _storeInfo parsed: ${json.encode(_storeInfo!.toJson())}');
          else
            debugPrint('[STORE UI] _storeInfo is null after parsing');
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('[STORE UI] error mapping store node: $e');
    }

    // Lógica para modo mapa/general
    try {
      String? mode;
      if (payload.containsKey('mode')) mode = payload['mode']?.toString();
      if (mode == null && payload.containsKey('type'))
        mode = payload['type']?.toString();
      if (mode != null && mounted)
        setState(() => _socketMode = mode?.toLowerCase());

      dynamic storesJson =
          payload['stores'] ?? payload['nearby'] ?? payload['stores_nearby'];
      List<Map<String, dynamic>> nearby = [];
      if (storesJson is List) {
        for (var e in storesJson) {
          if (e is Map) nearby.add(Map<String, dynamic>.from(e));
        }
      }
      if (nearby.isNotEmpty && mounted) setState(() => _nearbyStores = nearby);

      // Actualizar ubicación usuario si viene en payload
      try {
        final maybeLat =
            payload['user_lat'] ?? payload['lat'] ?? payload['userLatitude'];
        final maybeLng =
            payload['user_lng'] ?? payload['lng'] ?? payload['userLongitude'];
        final lat =
            maybeLat != null ? double.tryParse(maybeLat.toString()) : null;
        final lng =
            maybeLng != null ? double.tryParse(maybeLng.toString()) : null;
        if (lat != null && lng != null) {
          await SocketService().cacheLastUserLocation(lat, lng);
          if (mounted) setState(() => _userLatLng = LatLng(lat, lng));
        }
      } catch (_) {}
    } catch (_) {}

    // Lógica para modo perfil individual
    try {
      dynamic storeJson = payload['store'] ?? payload['store_info'] ?? payload;
      if (storeJson is List && storeJson.isNotEmpty) storeJson = storeJson[0];
      if (storeJson is Map) {
        final store = StoreInfo.fromJson(Map<String, dynamic>.from(storeJson));
        if (mounted) setState(() => _storeInfo = store);
      }
    } catch (_) {}
  }

  // ================= CONSTRUCTOR DE UI PRINCIPAL =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primary))
          : _errorMessage != null
              ? _buildErrorView()
              : _buildMainContent(),
    );
  }

  Widget _buildMainContent() {
    // 1. MODO MAPA (Sin cambios)
    if ((_socketMode ?? '').toLowerCase() == 'general') {
      return _buildGeneralMapView();
    }

    // 2. MODO PERFIL DE TIENDA (Corregido)
    final coverUrl =
        _detailNode?['cover_image_url'] ?? _detailNode?['cover_url'];
    final logoUrl = _detailNode?['logo_url'] ?? _detailNode?['logo'];

    // --- MEDIDAS EXACTAS PARA ALINEACIÓN PERFECTA ---
    const double coverHeight = 220.0;
    const double logoSize = 100.0;
    const double logoRadius = logoSize / 2;
    // La tarjeta blanca empieza un poco antes de que termine la portada (overlap)
    const double cardTopMargin = coverHeight - logoRadius;
    // El logo se posiciona centrado en esa línea de unión
    const double logoTopPosition = cardTopMargin - logoRadius;

    return Scaffold(
      backgroundColor: surfaceColor,
      // Esto permite que la imagen de fondo suba hasta la barra de estado
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundColor: Colors.white.withOpacity(0.9),
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded,
                  color: Colors.black87, size: 20),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                // CAPA 1: IMAGEN DE PORTADA (Fondo)
                SizedBox(
                  height: coverHeight,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      coverUrl != null && coverUrl.toString().isNotEmpty
                          ? Image.network(coverUrl, fit: BoxFit.cover)
                          : Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [primary, Color(0xFF6366F1)],
                                ),
                              ),
                              child: const Center(
                                child: Icon(Icons.store_mall_directory,
                                    size: 80, color: Colors.white24),
                              ),
                            ),
                      // Gradiente oscuro suave para que se vea bien la status bar
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.4),
                              Colors.transparent
                            ],
                            stops: const [0.0, 0.4],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // CAPA 2: TARJETA BLANCA (Contenido)
                Container(
                  margin: const EdgeInsets.only(top: cardTopMargin),
                  decoration: const BoxDecoration(
                    color: surfaceColor,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(30)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  constraints: BoxConstraints(
                    minHeight:
                        MediaQuery.of(context).size.height - cardTopMargin,
                  ),
                  child: Column(
                    children: [
                      // Espacio vital para el logo (mitad del logo + un poco de aire)
                      const SizedBox(height: logoRadius + 15),

                      _buildHeaderTitle(),
                      const SizedBox(height: 24),
                      _buildActionButtonsRow(),
                      const SizedBox(height: 24),
                      _buildInfoTiles(),
                      const SizedBox(height: 20),
                      _buildSocials(),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),

                // CAPA 3: LOGO FLOTANTE (Encima de todo)
                Positioned(
                  top: logoTopPosition,
                  child: Container(
                    width: logoSize,
                    height: logoSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        )
                      ],
                      border: Border.all(color: Colors.white, width: 4),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: ClipOval(
                      child: (logoUrl != null && logoUrl.toString().isNotEmpty)
                          ? Image.network(logoUrl, fit: BoxFit.cover)
                          : Container(
                              color: Colors.grey.shade100,
                              child: const Icon(Icons.store_rounded,
                                  color: primary, size: 50),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- VISTA DEL MAPA (TIPO UBER/GOOGLE MAPS) ---
  Widget _buildGeneralMapView() {
    if (_nearbyStores.isEmpty) {
      _storeService.fetchAllStores().then((list) {
        if (mounted) {
          setState(() => _nearbyStores = list.map((s) => s.toJson()).toList());
          _updateMarkers();
        }
      }).catchError((_) {});
    } else {
      _updateMarkers();
    }

    if (_userLatLng == null) {
      SocketService().getCachedUserLocation().then((loc) async {
        if (loc != null && mounted) {
          setState(() => _userLatLng = LatLng(loc['lat']!, loc['lng']!));
          _updateMarkers();
        } else {
          try {
            final pos = await Geolocator.getCurrentPosition(
                desiredAccuracy: LocationAccuracy.high);
            if (mounted)
              setState(() => _userLatLng = LatLng(pos.latitude, pos.longitude));
            _updateMarkers();
          } catch (_) {}
        }
      });
    }

    final initialCamera = CameraPosition(
      target: _userLatLng ?? const LatLng(20.9670, -89.6210),
      zoom: 13,
    );

    final sortedStores = List<Map<String, dynamic>>.from(_nearbyStores);
    if (_userLatLng != null) {
      try {
        for (var s in sortedStores) {
          final lat = double.tryParse(
              (s['latitude'] ?? s['lat'] ?? s['latitud'] ?? '').toString());
          final lng = double.tryParse(
              (s['longitude'] ?? s['lng'] ?? s['long'] ?? '').toString());
          if (lat != null && lng != null) {
            final meters = Geolocator.distanceBetween(
                _userLatLng!.latitude, _userLatLng!.longitude, lat, lng);
            s['_distance_m'] = meters;
          } else {
            s['_distance_m'] = double.infinity;
          }
        }
        sortedStores.sort((a, b) =>
            (a['_distance_m'] as double).compareTo(b['_distance_m'] as double));
      } catch (_) {}
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              // MAPA
              Container(
                height: 350,
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(30)),
                ),
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(30)),
                  child: GoogleMap(
                    initialCameraPosition: initialCamera,
                    markers: _markers,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                      Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer()),
                    },
                    onMapCreated: (controller) {
                      if (!_mapController.isCompleted)
                        _mapController.complete(controller);
                    },
                  ),
                ),
              ),

              // LISTADO
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on_rounded,
                            color: primary, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'Tiendas cercanas',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textMain,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            '${sortedStores.length} encontradas',
                            style: const TextStyle(
                                color: primary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold),
                          ),
                        )
                      ],
                    ),
                    const SizedBox(height: 16),
                    ...sortedStores.map((s) {
                      final name = s['business_name'] ??
                          s['name'] ??
                          'Tienda desconocida';
                      double? distanceKm;
                      if (s.containsKey('_distance_m') &&
                          s['_distance_m'] is double &&
                          s['_distance_m'] != double.infinity) {
                        distanceKm = (s['_distance_m'] as double) / 1000.0;
                      }

                      return _NearbyStoreCard(
                        name: name.toString(),
                        distanceKm: distanceKm,
                        onTap: () => _showStoreDetails(s),
                      );
                    }).toList(),
                    const SizedBox(height: 80),
                  ],
                ),
              )
            ],
          ),
        )
      ],
    );
  }

  void _updateMarkers() {
    final Set<Marker> newMarkers = {};
    final sorted = List<Map<String, dynamic>>.from(_nearbyStores);

    // (Lógica de ordenamiento repetida para asegurar consistencia)
    if (_userLatLng != null) {
      // ... (se asume ordenado arriba, pero para marcadores es igual)
    }

    const int maxMarkers = 20;
    final toShow = sorted.take(maxMarkers);

    for (var s in toShow) {
      final lat = double.tryParse((s['latitude'] ?? s['lat'] ?? '').toString());
      final lng =
          double.tryParse((s['longitude'] ?? s['lng'] ?? '').toString());
      final id = s['id']?.toString() ?? UniqueKey().toString();
      final name = s['business_name'] ?? s['name'] ?? 'Tienda';

      if (lat != null && lng != null) {
        newMarkers.add(Marker(
          markerId: MarkerId(id),
          position: LatLng(lat, lng),
          infoWindow: InfoWindow(title: name.toString()),
          onTap: () => _showStoreDetails(s),
        ));
      }
    }

    if (mounted) setState(() => _markers = newMarkers);
  }

  Future<void> _showStoreDetails(Map<String, dynamic> s) async {
    final name = s['business_name'] ?? s['name'] ?? 'Tienda';
    final id = s['id']?.toString();
    final lat = double.tryParse(
        (s['latitude'] ?? s['lat'] ?? s['latitud'] ?? '').toString());
    final lng = double.tryParse(
        (s['longitude'] ?? s['lng'] ?? s['long'] ?? '').toString());
    double? distanceKm;
    if (_userLatLng != null && lat != null && lng != null) {
      try {
        final meters = Geolocator.distanceBetween(
            _userLatLng!.latitude, _userLatLng!.longitude, lat, lng);
        distanceKm = meters / 1000.0;
      } catch (_) {}
    }

    final address = s['address'] ?? s['direccion'] ?? s['location'] ?? '-';
    final phone =
        s['phone'] ?? (s['user'] is Map ? s['user']['phone'] : null) ?? '';
    final cover = s['cover_image_url'] ?? s['cover'] ?? s['logo'] ?? null;

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.38,
          minChildSize: 0.2,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, controller) {
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: SingleChildScrollView(
                controller: controller,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    if (cover != null && cover.toString().isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(cover.toString(),
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name.toString(),
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              Text(address.toString(),
                                  style: const TextStyle(color: textMuted)),
                            ],
                          ),
                        ),
                        if (distanceKm != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 8.0),
                            child: Column(
                              children: [
                                const Icon(Icons.near_me_rounded,
                                    color: Colors.green),
                                const SizedBox(height: 4),
                                Text('${distanceKm.toStringAsFixed(2)} km',
                                    style: const TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                          )
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (phone.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.phone,
                              size: 18, color: Colors.green),
                          const SizedBox(width: 8),
                          Text(phone.toString(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: primary),
                            onPressed: () {
                              // Close the sheet and either navigate or load details in-place.
                              Navigator.of(ctx).pop();
                              if (id == null) return;

                              // If this widget already represents that store, do nothing.
                              if (widget.storeId != null &&
                                  widget.storeId == id) return;

                              // Determine if we can push a new route safely.
                              bool canPush = false;
                              try {
                                canPush = Navigator.of(context).canPop() ||
                                    (MyApp.navigatorKey.currentState != null &&
                                        MyApp.navigatorKey.currentState!
                                            .canPop());
                              } catch (_) {
                                canPush = false;
                              }

                              if (canPush) {
                                Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) =>
                                        StoreInfoScreen(storeId: id)));
                              } else {
                                // No navigator to push onto (possibly standalone); load in-place instead.
                                _loadStoreInfoById(id);
                              }
                            },
                            child: const Text('Ver tienda'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              Navigator.of(ctx).pop();
                              if (lat != null && lng != null) {
                                try {
                                  if (_mapController.isCompleted) {
                                    final controller =
                                        await _mapController.future;
                                    await controller.animateCamera(
                                        CameraUpdate.newCameraPosition(
                                            CameraPosition(
                                                target: LatLng(lat, lng),
                                                zoom: 16)));
                                  }
                                } catch (_) {}
                              }
                            },
                            child: const Text('Ir al mapa'),
                          ),
                        )
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // --- MÓDULOS DEL PERFIL INDIVIDUAL ---

  Widget _buildHeaderTitle() {
    final data = _detailNode;
    final businessName = data?['business_name']?.toString() ??
        _storeInfo?.businessName ??
        'Tienda';
    final ownerName =
        data?['owner_name']?.toString() ?? _storeInfo?.businessName ?? '-';

    String categoryName = '';
    if (data != null && data['category'] is Map) {
      categoryName = data['category']['name']?.toString() ?? '';
    } else if (_storeInfo?.categories.isNotEmpty == true) {
      categoryName = _storeInfo!.categories.first;
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                businessName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w900, color: textMain),
              ),
            ),
            if (_isVerified) ...[
              const SizedBox(width: 8),
              const Icon(Icons.verified, color: Colors.blue, size: 22),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(ownerName, style: const TextStyle(color: textMuted, fontSize: 14)),
        if (categoryName.isNotEmpty) ...[
          const SizedBox(height: 12),
          Chip(
            label: Text(categoryName,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            backgroundColor: primary.withOpacity(0.08),
            labelPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            side: BorderSide(color: primary.withOpacity(0.12)),
          ),
        ],
      ],
    );
  }

  Widget _buildActionButtonsRow() {
    String phone = '';
    String email = '';
    String? mapUrl = _detailNode?['map_url'];

    if (_detailNode != null && _detailNode!['user'] is Map) {
      final user = _detailNode!['user'];
      phone = user['phone']?.toString() ?? '';
      email = user['email']?.toString() ?? '';
    } else {
      phone = _storeInfo?.phone ?? '';
      email = _storeInfo?.email ?? '';
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Icon-only circular buttons (sin texto)
        _CircleActionButton(
          icon: Icons.call,
          color: Colors.green,
          onTap: () => debugPrint('Llamar: $phone'),
        ),
        const SizedBox(width: 14),
        _CircleActionButton(
          icon: Icons.map,
          color: Colors.blue,
          onTap: () => debugPrint('Mapa: $mapUrl'),
        ),
        const SizedBox(width: 14),
        _CircleActionButton(
          icon: Icons.email,
          color: Colors.orange,
          onTap: () => debugPrint('Email: $email'),
        ),
      ],
    );
  }

  Widget _buildInfoTiles() {
    final openingHours =
        _detailNode != null && _detailNode!['opening_hours'] is Map
            ? Map<String, dynamic>.from(_detailNode!['opening_hours'])
            : <String, dynamic>{};

    String address = _getData(_storeInfo?.address, 'address');
    if (address == '-')
      address =
          _getData(null, 'direccion', fallback: 'Dirección no disponible');

    final description =
        _getData(_storeInfo?.description, 'description', fallback: '');

    // Productos (si vienen en el payload)
    final products = <Map<String, dynamic>>[];
    if (_detailNode != null && _detailNode!['products'] is List) {
      for (var p in _detailNode!['products']) {
        if (p is Map) products.add(Map<String, dynamic>.from(p));
      }
    }

    return Column(
      children: [
        if (description.isNotEmpty && description != '-')
          _SectionCard(
            title: "Sobre nosotros",
            icon: Icons.storefront_rounded,
            child: Text(description,
                style: const TextStyle(color: Color(0xFF4B5563), height: 1.5)),
          ),
        const SizedBox(height: 16),
        _SectionCard(
          title: "Ubicación",
          icon: Icons.location_on_rounded,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(address,
                    style: const TextStyle(color: textMain, fontSize: 15)),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => debugPrint('Abrir en Maps: $address'),
                icon: const Icon(Icons.directions, size: 16),
                label: const Text('Abrir'),
                style: ElevatedButton.styleFrom(backgroundColor: primary),
              )
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (openingHours.isNotEmpty)
          _SectionCard(
            title: "Horarios",
            icon: Icons.access_time_rounded,
            child: Column(
              children: openingHours.entries
                  .map((e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_capitalize(e.key),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: textMain)),
                            Text(e.value.toString(),
                                style: const TextStyle(color: textMuted)),
                          ],
                        ),
                      ))
                  .toList(),
            ),
          ),
        const SizedBox(height: 16),
        _SectionCard(
          title: 'Productos',
          icon: Icons.list_alt,
          child: products.isEmpty
              ? const Text('No hay productos disponibles',
                  style: TextStyle(color: Colors.black54))
              : SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (_, i) {
                      final p = products[i];
                      final name = p['name'] ?? p['title'] ?? 'Producto';
                      final img = p['image'] ?? p['cover'] ?? null;
                      return Container(
                        width: 160,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (img != null)
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(img.toString(),
                                      fit: BoxFit.cover,
                                      width: double.infinity),
                                ),
                              )
                            else
                              Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Center(
                                    child: Icon(Icons.store, size: 28)),
                              ),
                            const SizedBox(height: 8),
                            Text(name.toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      );
                    },
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemCount: products.length,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSocials() {
    final socials = _detailNode?['social_links'];
    if (socials is! Map) return const SizedBox.shrink();

    return Column(
      children: [
        const Text("Síguenos en redes",
            style: TextStyle(
                fontSize: 14, color: textMuted, fontWeight: FontWeight.w500)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          children: [
            if (socials['facebook'] != null)
              _SocialIcon(icon: Icons.facebook, color: const Color(0xFF1877F2)),
            if (socials['instagram'] != null)
              _SocialIcon(
                  icon: Icons.camera_alt, color: const Color(0xFFE4405F)),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.store_mall_directory,
                size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(_errorMessage ?? 'Error desconocido',
                textAlign: TextAlign.center,
                style: const TextStyle(color: textMuted)),
            const SizedBox(height: 24),
            TextButton(
                onPressed: _loadDefaultStore, child: const Text("Reintentar")),
          ],
        ),
      ),
    );
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}

// Nota: la extensión `transform` sobre Stack fue removida porque devolvía `null`
// y causaba que la UI del perfil quedara vacía. Usamos `Transform.translate`
// donde se requiere desplazar widgets.

// ================= WIDGETS PERSONALIZADOS =================

class _CircleActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CircleActionButton(
      {required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          shape: BoxShape.circle,
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard(
      {required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 15,
              offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF4338CA)),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937))),
            ],
          ),
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1)),
          child,
        ],
      ),
    );
  }
}

class _SocialIcon extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _SocialIcon({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)
        ],
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }
}

class _NearbyStoreCard extends StatelessWidget {
  final String name;
  final double? distanceKm;
  final VoidCallback onTap;

  const _NearbyStoreCard({
    required this.name,
    required this.distanceKm,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF1F2937);
    const textMuted = Color(0xFF9CA3AF);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      const Icon(Icons.store_rounded, color: primary, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (distanceKm != null) ...[
                            const Icon(Icons.near_me_rounded,
                                size: 14, color: Colors.green),
                            const SizedBox(width: 4),
                            Text(
                              '${distanceKm!.toStringAsFixed(2)} km',
                              style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13),
                            ),
                            const SizedBox(width: 8),
                            Text('•',
                                style: TextStyle(color: Colors.grey.shade300)),
                            const SizedBox(width: 8),
                          ],
                          const Text(
                            'Ver detalles',
                            style: TextStyle(color: textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
