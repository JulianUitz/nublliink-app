import 'package:flutter/foundation.dart';

/// Simple debug logger wrapper
class Log {
  static void d(String tag, String message) {
    if (kDebugMode) debugPrint('[$tag] $message');
  }

  static void e(String tag, Object error, [StackTrace? stack]) {
    if (kDebugMode) {
      debugPrint('[$tag][ERROR] $error');
      if (stack != null) debugPrint(stack.toString());
    }
  }
}
