class UserModel {
  final String id;
  final String? name;
  final String? email;
  final String? phone;
  final String? username;
  final String? role;
  final String? createdAt;
  final dynamic store;
  final String? stripeCustomerId;
  final bool isGuest;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.username,
    this.role,
    this.createdAt,
    this.store,
    this.stripeCustomerId,
    this.isGuest = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'username': username,
      'role': role,
      'createdAt': createdAt,
      'store': store,
      'stripeCustomerId': stripeCustomerId,
      'isGuest': isGuest,
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] ?? json['_id'] ?? json['userId']).toString(),
      name: json['name'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      username: json['username'] as String?,
      role: json['role'] as String?,
      createdAt: json['created_at'] as String? ?? json['createdAt'] as String?,
      store: json['store'],
      stripeCustomerId: json['stripe_customer_id'] as String? ??
          json['stripeCustomerId'] as String?,
      isGuest: json['isGuest'] as bool? ?? false,
    );
  }
}
