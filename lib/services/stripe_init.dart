import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_stripe/flutter_stripe.dart';

/// Small helper to centralize Stripe native SDK initialization.
class StripeInit {
  static bool initialized = false;
  static String? _publishableKey;

  /// If init failed, this contains the last error message (for diagnostics).
  static String? lastError;

  /// Initialize Stripe with the given publishable key. Safe to call
  /// multiple times; subsequent calls are no-ops.
  static Future<void> init({required String publishableKey}) async {
    if (kIsWeb) return; // nothing to do on web
    if (initialized) return;

    _publishableKey = publishableKey;

    // Set key and apply settings (initializes native SDKs)
    Stripe.publishableKey = publishableKey;
    try {
      await Stripe.instance.applySettings();
      initialized = true;
    } catch (e) {
      // Record the error for diagnostics and rethrow so callers can log.
      lastError = e.toString();
      // ignore: avoid_print
      print('StripeInit: applySettings failed: $e');
      rethrow;
    }
  }

  /// If initialization hasn't happened yet, try again using the stored
  /// publishable key (if available). Returns true if initialized.
  static Future<bool> ensureInitialized() async {
    if (kIsWeb) return true;
    if (initialized) return true;
    if (_publishableKey == null) return false;
    try {
      await init(publishableKey: _publishableKey!);
      return initialized;
    } catch (_) {
      lastError = _.toString();
      return false;
    }
  }
}
