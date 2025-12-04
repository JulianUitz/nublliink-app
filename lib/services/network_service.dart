// lib/services/network_service.dart
// Conditional export: choose the platform-specific implementation.
export 'network_service_io.dart'
    if (dart.library.html) 'network_service_web.dart';
