// lib/models/store_info.dart

/// Modelo para representar información pública de una tienda
/// Corresponde a la respuesta de GET /app/store/{id}
class StoreInfo {
  final String id;
  final String businessName;
  final String? address;
  final String? phone;
  final String? email;
  final double? latitude;
  final double? longitude;
  final String? description;
  final List<String> categories; // Categorías de productos
  final Map<String, dynamic>? schedule; // Horarios

  StoreInfo({
    required this.id,
    required this.businessName,
    this.address,
    this.phone,
    this.email,
    this.latitude,
    this.longitude,
    this.description,
    this.categories = const [],
    this.schedule,
  });

  /// Constructor desde JSON
  factory StoreInfo.fromJson(Map<String, dynamic> json) {
    // Parsear categorías
    List<String> cats = [];
    final catsField = json['categories'] ?? json['tags'];
    if (catsField is List) {
      cats = catsField.whereType<String>().toList();
    }

    // Parsear coordenadas
    double? lat;
    double? lon;
    if (json['latitude'] is num) lat = (json['latitude'] as num).toDouble();
    if (json['longitude'] is num) lon = (json['longitude'] as num).toDouble();

    return StoreInfo(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      businessName: json['businessName'] ?? json['business_name'] ?? json['name'] ?? 'Tienda',
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      latitude: lat,
      longitude: lon,
      description: json['description'] as String?,
      categories: cats,
      schedule: json['schedule'] is Map ? Map<String, dynamic>.from(json['schedule']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'businessName': businessName,
      'address': address,
      'phone': phone,
      'email': email,
      'latitude': latitude,
      'longitude': longitude,
      'description': description,
      'categories': categories,
      'schedule': schedule,
    };
  }
}
