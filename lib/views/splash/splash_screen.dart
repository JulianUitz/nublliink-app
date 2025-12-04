import 'package:flutter/material.dart';
import 'package:nubliink/providers/auth_provider.dart';
import 'package:nubliink/utils/routes.dart';
import 'package:provider/provider.dart';
import 'package:nubliink/utils/logger.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );

    _controller.forward();

    _init();
  }

  Future<void> _init() async {
    await Future.delayed(const Duration(milliseconds: 400));
    // ignore: use_build_context_synchronously
    final auth = Provider.of<AuthProvider>(context, listen: false);
    Log.d('SPLASH', 'Iniciando auto-login');
    await auth.tryAutoLogin();
    Log.d('SPLASH', 'Auth status: ${auth.status}');
    if (auth.status == AuthStatus.authenticated) {
      if (!mounted) return;
      Log.d('SPLASH', 'Navegando a Main');
      Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.main, (route) => false);
    } else {
      if (!mounted) return;
      Log.d('SPLASH', 'Navegando a Login');
      Navigator.of(context)
          .pushNamedAndRemoveUntil(Routes.login, (route) => false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFF3F4F6); // Secondary / background
    const primaryDark = Color(0xFF312E81);
    const textMain = Color(0xFF111827);

    return Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(
                  scale: _animation,
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          )
                        ]),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Image.asset(
                        'assets/icon/NublinkLogo.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        semanticLabel: 'Nubliink',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Nubliink',
                  style: TextStyle(
                    color: textMain,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(primaryDark),
                ),
                const SizedBox(height: 20),
                Text(
                  'Cargando tienda...',
                  style: TextStyle(
                    color: textMain,
                    fontSize: 16,
                  ),
                )
              ],
            ),
          ),
        ));
  }
}
