import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'services/stripe_init.dart';
import 'package:provider/provider.dart';
import 'utils/app_theme.dart';
import 'utils/routes.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/history_provider.dart';
import 'services/session_manager.dart';
import 'services/socket_service.dart';
import 'services/network_service.dart';

/// Widget that displays the child app and shows a full-screen offline
/// message when the `NetworkService` reports no connectivity.
class ConnectivityWatcher extends StatefulWidget {
  final Widget child;
  const ConnectivityWatcher({Key? key, required this.child}) : super(key: key);

  @override
  State<ConnectivityWatcher> createState() => _ConnectivityWatcherState();
}

class _ConnectivityWatcherState extends State<ConnectivityWatcher> {
  bool _online = true;
  StreamSubscription<bool>? _sub;

  @override
  void initState() {
    super.initState();
    // start network service if not started (initialize was called in main)
    _online = NetworkService().isOnline;
    _sub = NetworkService().onStatusChange.listen((s) {
      if (mounted) setState(() => _online = s);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topLeft,
      children: [
        widget.child,
        if (!_online)
          Positioned.fill(
            child: Material(
              color: Colors.white,
              child: SafeArea(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off, size: 88, color: Colors.grey),
                    const SizedBox(height: 18),
                    const Text('Sin conexión',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.0),
                      child: Text(
                        'Conéctate a una red para usar la aplicación',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, color: Colors.black54),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                      onPressed: () async {
                        await NetworkService().checkNow();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    const publishableKey =
        'pk_test_51SOudF9GTPj1DxpueF2VRMvnCOPMejZYAQxkYUJCjzITY7vLidxje2EGcyFau41V7WISXXO93VqNB75ewrrt4WRa00si1fKIuw';
    try {
      await StripeInit.init(publishableKey: publishableKey);
    } catch (e) {
      print('Stripe initialization error: $e');
    }
  }

  // Initialize network checker early so widgets can react immediately.
  try {
    await NetworkService().initialize();
  } catch (_) {}
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => HistoryProvider()),
      ],
      // LifecycleWatcher stays above MaterialApp so it can observe app state.
      // ConnectivityWatcher is applied inside MaterialApp.builder so its
      // widgets have access to Directionality and Theme provided by
      // MaterialApp (prevents errors on web where Icon/Text need Directionality).
      child: LifecycleWatcher(
        child: MaterialApp(
          title: 'Nubliink',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          initialRoute: Routes.splash,
          onGenerateRoute: onGenerateRoute,
          builder: (context, child) {
            return ConnectivityWatcher(child: child ?? const SizedBox.shrink());
          },
        ),
      ),
    );
  }
}

class LifecycleWatcher extends StatefulWidget {
  final Widget child;
  const LifecycleWatcher({Key? key, required this.child}) : super(key: key);

  @override
  State<LifecycleWatcher> createState() => _LifecycleWatcherState();
}

class _LifecycleWatcherState extends State<LifecycleWatcher>
    with WidgetsBindingObserver {
  // Keep a reference to AuthProvider to listen for status changes
  AuthProvider? _authProvider;
  VoidCallback? _authListener;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After first frame, check if auth is already recovered and connect socket.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        _authProvider = Provider.of<AuthProvider>(context, listen: false);
        if (_authProvider != null) {
          if (_authProvider!.status == AuthStatus.authenticated) {
            SocketService().connect();
          }
          // Listen for future auth changes (e.g., auto-login completes)
          _authListener = () {
            try {
              if (_authProvider!.status == AuthStatus.authenticated) {
                SocketService().connect();
              }
            } catch (_) {}
          };
          _authProvider!.addListener(_authListener!);
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    try {
      if (_authProvider != null && _authListener != null) {
        _authProvider!.removeListener(_authListener!);
      }
    } catch (_) {}
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    super.didChangeAppLifecycleState(state);
    // When the app resumes from background, try to revive socket connection
    // and refresh any stale socket state. Do not force a sign-out here to
    // improve resilience; the UI/auth flow can still handle auth errors.
    if (state == AppLifecycleState.resumed) {
      try {
        // Try to reconnect with the (possibly refreshed) token.
        SocketService().refreshTokenAndReconnect();
      } catch (e) {
        // ignore errors
      }
    }

    // Only sign out when the app is detached (likely removed from recent apps)
    if (state == AppLifecycleState.detached) {
      try {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (auth.status != AuthStatus.unauthenticated) {
          await SessionManager().signOut(context);
        }
      } catch (e) {
        // ignore errors
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
