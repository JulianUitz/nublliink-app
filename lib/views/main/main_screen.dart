// lib/views/main/main_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nubliink/services/socket_service.dart';
import 'package:nubliink/utils/logger.dart';
import 'package:nubliink/views/history/history_screen.dart';
import 'package:nubliink/views/scan/scan_view.dart';
import 'package:nubliink/views/store/store_info_screen.dart';
import 'package:nubliink/views/account/account_screen.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../utils/routes.dart';

class MainScreen extends StatefulWidget {
  final int initialIndex;
  const MainScreen({super.key, this.initialIndex = 0});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  StreamSubscription<Position>? _positionSub;
  bool _locationActive = false;
  final SocketService _socketService = SocketService();

  // Método para cambiar de tab programáticamente
  void _navigateToTab(int index) {
    setState(() => _currentIndex = index);
  }

  List<Widget> _buildScreens() {
    return [
      ScanView(),
      HistoryScreen(
        // Pasar callback para que el botón "Escanear ahora" cambie al tab de escanear
        onNavigateToScan: () => _navigateToTab(0),
      ),
      StoreInfoScreen(),
      const AccountScreen(),
    ];
  }

  @override
  void initState() {
    super.initState();
    // Initialize current index from widget (allows other screens to open MainScreen at a specific tab)
    _currentIndex = widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _socketService.connect();
      _startLocationAndSocket();
    });
  }

  @override
  void dispose() {
    _stopLocationAndSocket();
    super.dispose();
  }

  Future<void> _startLocationAndSocket() async {
    if (_locationActive) return;
    final ok = await _ensurePermission();
    if (!ok) return;
    if (!mounted) return;

    final settings = const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 20,
    );
    _positionSub =
        Geolocator.getPositionStream(locationSettings: settings).listen((pos) {
      // Debug: imprimir en consola las coordenadas capturadas
      print('[GPS] posición: lat=${pos.latitude}, lng=${pos.longitude}');
      print('[SOCKET] enviando coordenadas al servidor...');
      _socketService.emitUserLocation(
        lat: pos.latitude,
        lng: pos.longitude,
      );
      // También cachear la ubicación para que otras pantallas (ej. mapa)
      // puedan leerla sin pedir permisos nuevamente.
      try {
        _socketService.cacheLastUserLocation(pos.latitude, pos.longitude);
      } catch (_) {}
    });
    if (!mounted) return;
    setState(() {
      _locationActive = true;
    });
  }

  Future<void> _stopLocationAndSocket() async {
    await _positionSub?.cancel();
    _positionSub = null;
    _socketService.disconnect();
    _locationActive = false;
  }

  Future<bool> _ensurePermission() async {
    Log.d('MAIN', '🔐 _ensurePermission() iniciado');

    Log.d('MAIN', '   → Verificando permiso actual...');
    LocationPermission permission = await Geolocator.checkPermission();
    Log.d('MAIN', '   → Permiso actual: $permission');

    if (permission == LocationPermission.denied) {
      Log.d('MAIN', '   ⚠️ Permiso DENIED - solicitando al usuario');
      permission = await Geolocator.requestPermission();
      Log.d('MAIN', '   → Respuesta del usuario: $permission');
    }

    if (permission == LocationPermission.deniedForever) {
      Log.d('MAIN',
          '   ❌ Permiso DENIED FOREVER - usuario rechazó permanentemente');
      Log.d('MAIN', '   → El usuario debe habilitar manualmente en ajustes');
      return false;
    }

    Log.d(
        'MAIN', '   → Verificando si servicios de ubicación están activos...');
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    Log.d('MAIN',
        '   → Servicios de ubicación: ${serviceEnabled ? "ACTIVOS" : "INACTIVOS"}');

    final granted = serviceEnabled &&
        (permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always ||
            permission == LocationPermission.unableToDetermine);

    Log.d('MAIN',
        '   → Resultado final: ${granted ? "✅ CONCEDIDO" : "❌ DENEGADO"}');
    return granted;
  }

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF111827);

    return Scaffold(
      // No AppBar: account action is placed in the BottomNavigationBar
      body: IndexedStack(
        index: _currentIndex,
        children: _buildScreens(),
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            )
          ],
          gradient: LinearGradient(
            colors: [Colors.white, Colors.grey.shade50],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) {
              // Switch tabs in-place for all items (Account is now tab index 3)
              setState(() => _currentIndex = index);
            },
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: primary,
            unselectedItemColor: textMain.withOpacity(0.5),
            showUnselectedLabels: true,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w400),
            type: BottomNavigationBarType.fixed,
            items: [
              BottomNavigationBarItem(
                icon: const Icon(Icons.qr_code_scanner, size: 22),
                activeIcon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primary.withOpacity(0.25),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child: const Icon(Icons.qr_code_scanner,
                      size: 22, color: Colors.white),
                ),
                label: 'Escanear',
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.history, size: 22),
                activeIcon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primary.withOpacity(0.25),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child:
                      const Icon(Icons.history, size: 22, color: Colors.white),
                ),
                label: 'Historial',
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.store, size: 22),
                activeIcon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primary.withOpacity(0.25),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child: const Icon(Icons.store, size: 22, color: Colors.white),
                ),
                label: 'Tienda',
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.person_outline, size: 22),
                activeIcon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primary.withOpacity(0.25),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child: const Icon(Icons.person_outline,
                      size: 22, color: Colors.white),
                ),
                label: 'Cuenta',
              ),
            ],
          ),
        ),
      ),
      // Slightly raise the FAB so it sits more comfortably above the navbar
      floatingActionButton: Consumer<CartProvider>(
        builder: (context, cart, _) => Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              FloatingActionButton(
                onPressed: () => Navigator.pushNamed(context, Routes.cart),
                backgroundColor: primary,
                child: const Icon(Icons.shopping_cart),
              ),
              if (cart.itemCount > 0)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      '${cart.itemCount}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
