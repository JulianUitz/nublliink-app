// lib/utils/routes.dart
import 'package:flutter/material.dart';
import 'package:nubliink/views/auth/login_screen.dart';
import 'package:nubliink/views/auth/register_screen.dart';

import 'package:nubliink/views/history/history_screen.dart';
import 'package:nubliink/views/history/order_detail_screen.dart';

import 'package:nubliink/views/main/main_screen.dart';
import 'package:nubliink/views/main/guest_main_screen.dart';

import 'package:nubliink/views/payment/confirmation_screen.dart';
import 'package:nubliink/views/payment/payment_screen.dart';
import 'package:nubliink/views/product/product_detail_screen.dart';
import 'package:nubliink/views/scan/main_scan_screen.dart';
import 'package:nubliink/views/splash/splash_screen.dart';
import 'package:nubliink/views/store/store_info_screen.dart';
import 'package:nubliink/views/debug/all_screens_hub.dart';
import 'package:nubliink/views/cart/cart_screen.dart';

class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const main = '/main';
  static const mainGuest = '/main_guest';
  static const scan = '/scan';
  static const history = '/history';
  static const store = '/store';
  static const cart = '/cart';
  static const payment = '/payment';
  static const confirmation = '/confirmation';
  static const product = '/product'; // use /product/123
  static const order = '/order';
  static const demo = '/demo';
  static const account = '/account';
  static const debugSocket = '/debug/socket';
}

Route<dynamic>? onGenerateRoute(RouteSettings settings) {
  final uri = Uri.parse(settings.name ?? '');

  switch (uri.path) {
    case Routes.splash:
      return MaterialPageRoute(builder: (_) => const SplashScreen());
    case Routes.login:
      return MaterialPageRoute(builder: (_) => const LoginScreen());
    case Routes.register:
      return MaterialPageRoute(builder: (_) => const RegisterScreen());
    case Routes.main:
      return MaterialPageRoute(builder: (_) => const MainScreen());
    case Routes.mainGuest:
      return MaterialPageRoute(builder: (_) => const GuestMainScreen());
    case Routes.scan:
      return MaterialPageRoute(builder: (_) => const MainScanScreen());
    case Routes.history:
      return MaterialPageRoute(builder: (_) => const HistoryScreen());
    case Routes.store:
      return MaterialPageRoute(builder: (_) => const StoreInfoScreen());
    case Routes.cart:
      return MaterialPageRoute(builder: (_) => const CartScreen());
    case Routes.account:
      // Route kept for direct links: open main flow at the Account tab.
      return MaterialPageRoute(
          builder: (_) => const MainScreen(initialIndex: 3));
    case Routes.payment:
      // Allow passing productId and isReservation via RouteSettings.arguments
      final args = settings.arguments;
      if (args is Map<String, dynamic>) {
        final pid =
            (args['productId'] ?? args['productId'])?.toString() ?? 'demo';
        final isReservation = args['isReservation'] == true;
        final mode = (args['mode'] is String) ? args['mode'] as String : null;
        final storeId = args['storeId'] is int ? args['storeId'] as int : null;
        return MaterialPageRoute(
            builder: (_) => PaymentScreen(
                  productId: pid,
                  isReservation: isReservation,
                  mode: mode,
                  storeId: storeId,
                ));
      }
      return MaterialPageRoute(
          builder: (_) =>
              const PaymentScreen(productId: 'demo', isReservation: false));
    case Routes.confirmation:
      final args = settings.arguments;
      if (args is Map<String, dynamic>) {
        final orderId =
            (args['orderId'] ?? args['id'] ?? 'demo-order').toString();
        final isReservation = args['isReservation'] == true;
        return MaterialPageRoute(
            builder: (_) => ConfirmationScreen(
                  orderId: orderId,
                  isReservation: isReservation,
                ));
      }
      return MaterialPageRoute(
          builder: (_) => const ConfirmationScreen(orderId: 'demo-order'));
    case Routes.demo:
      return MaterialPageRoute(builder: (_) => const AllScreensHub());
    default:
      // /product/123
      if (uri.pathSegments.isNotEmpty && uri.pathSegments[0] == 'product') {
        final id = uri.pathSegments.length > 1
            ? uri.pathSegments[1]
            : uri.queryParameters['id'];
        if (id != null) {
          return MaterialPageRoute(
              builder: (_) => ProductDetailScreen(productId: id));
        }
      }
      if (uri.pathSegments.isNotEmpty && uri.pathSegments[0] == 'order') {
        final id = uri.pathSegments.length > 1
            ? uri.pathSegments[1]
            : uri.queryParameters['id'];
        if (id != null) {
          return MaterialPageRoute(
              builder: (_) => OrderDetailScreen(orderId: id));
        }
      }
  }

  return MaterialPageRoute(builder: (_) => const SplashScreen());
}
