import 'package:flutter/material.dart';
import 'package:nubliink/utils/routes.dart';
import 'package:nubliink/views/auth/login_screen.dart';
import 'package:nubliink/views/auth/register_screen.dart';
import 'package:nubliink/views/history/history_screen.dart';
import 'package:nubliink/views/main/guest_main_screen.dart';
import 'package:nubliink/views/main/main_screen.dart';
import 'package:nubliink/views/payment/confirmation_screen.dart';
import 'package:nubliink/views/payment/payment_screen.dart';
import 'package:nubliink/views/product/product_detail_screen.dart';
import 'package:nubliink/views/scan/main_scan_screen.dart';
import 'package:nubliink/views/scan/scan_view.dart';
import 'package:nubliink/views/splash/splash_screen.dart';
import 'package:nubliink/views/store/store_info_screen.dart';

class AllScreensHub extends StatelessWidget {
  const AllScreensHub({super.key});

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF111827);
    const textMuted = Color(0xFF6A688B);
    const bg = Color(0xFFF3F4F6);

    Widget tile(String title, VoidCallback onTap,
        {String? subtitle, IconData icon = Icons.arrow_forward_ios}) {
      return Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: primary),
          title: Text(title,
              style: const TextStyle(
                  color: textMain, fontWeight: FontWeight.w600)),
          subtitle: subtitle == null
              ? null
              : Text(subtitle, style: const TextStyle(color: textMuted)),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('Mapa de pantallas'),
        backgroundColor: Colors.white,
        foregroundColor: textMain,
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Flujo estático',
              style: TextStyle(
                  color: textMain, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          tile(
              'Splash',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SplashScreen())),
              icon: Icons.bubble_chart_outlined),
          tile(
              'Login',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const LoginScreen())),
              icon: Icons.login),
          tile(
              'Registro',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen())),
              icon: Icons.app_registration),
          tile(
              'Main (tabs)',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MainScreen())),
              icon: Icons.home_outlined),
          tile(
              'Main Invitado',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const GuestMainScreen())),
              icon: Icons.person_outline),
          const SizedBox(height: 16),
          const Text('Secciones y detalle',
              style: TextStyle(
                  color: textMain, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          tile(
              'Scan (main)',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const MainScanScreen())),
              icon: Icons.qr_code_scanner),
          tile(
              'Scan (UI completa)',
              () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const ScanView())),
              icon: Icons.camera_alt_outlined),
          tile(
              'Historial',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen())),
              icon: Icons.history),
          tile(
              'Tienda/Info',
              () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const StoreInfoScreen())),
              icon: Icons.store_outlined),
          tile(
              'Producto (demo)',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          const ProductDetailScreen(productId: 'demo-123'))),
              icon: Icons.shopping_bag_outlined),
          tile(
              'Pago (demo)',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PaymentScreen(
                          productId: 'demo-123', isReservation: false))),
              icon: Icons.payment),
          tile(
              'Confirmación (demo)',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          const ConfirmationScreen(orderId: 'order-xyz'))),
              icon: Icons.check_circle_outline),
          const SizedBox(height: 16),
          const Text('Utilidades',
              style: TextStyle(
                  color: textMain, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          tile('Socket + Ubicación (demo)',
              () => Navigator.pushNamed(context, Routes.debugSocket),
              icon: Icons.wifi_tethering),
          tile('Ir a rutas nombradas: /scan',
              () => Navigator.pushNamed(context, Routes.scan),
              icon: Icons.alt_route),
          tile('Ir a rutas nombradas: /product/demo-abc',
              () => Navigator.pushNamed(context, '${Routes.product}/demo-abc'),
              icon: Icons.alt_route),
        ],
      ),
    );
  }
}
