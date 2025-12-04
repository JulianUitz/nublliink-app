import 'package:flutter/foundation.dart';
import 'package:nubliink/providers/cart_provider.dart';

enum OrderStatus {
  pending,
  paid,
  delivered,
  cancelled,
}

class OrderItem {
  final String orderId;
  final String productId;
  final String productName;
  final double amount;
  final DateTime date;
  final bool isReservation;
  final OrderStatus status;
  final String? imageUrl;

  OrderItem({
    required this.orderId,
    required this.productId,
    required this.productName,
    required this.amount,
    required this.date,
    this.isReservation = false,
    this.status = OrderStatus.pending,
    this.imageUrl,
  });
}

class HistoryProvider with ChangeNotifier {
  final List<OrderItem> _orders = [];

  List<OrderItem> get orders => [..._orders];

  List<OrderItem> get pendingOrders =>
      _orders.where((order) => order.status == OrderStatus.pending).toList();

  List<OrderItem> get completedOrders =>
      _orders.where((order) => order.status == OrderStatus.delivered).toList();

  OrderItem? getOrderById(String orderId) {
    try {
      return _orders.firstWhere((order) => order.orderId == orderId);
    } catch (e) {
      return null;
    }
  }

  /// Adds an order to history. If [orderId] is provided it will be used;
  /// otherwise a new one will be generated. Returns the orderId created/used.
  Future<String> addOrder(Map<String, CartItem> items, {
    required String productId,
    required String productName,
    required double amount,
    bool isReservation = false,
    String? imageUrl,
    String? orderId,
  }) async {
    final id = orderId ?? 'ORD${DateTime.now().millisecondsSinceEpoch}';

    _orders.insert(
      0,
      OrderItem(
        orderId: id,
        productId: productId,
        productName: productName,
        amount: amount,
        date: DateTime.now(),
        isReservation: isReservation,
        status: isReservation ? OrderStatus.pending : OrderStatus.paid,
        imageUrl: imageUrl,
      ),
    );

    notifyListeners();
    return id;
  }

  Future<bool> updateOrderStatus(String orderId, OrderStatus newStatus) async {
    try {
      final orderIndex =
          _orders.indexWhere((order) => order.orderId == orderId);
      if (orderIndex < 0) return false;

      final existing = _orders[orderIndex];
      _orders[orderIndex] = OrderItem(
        orderId: existing.orderId,
        productId: existing.productId,
        productName: existing.productName,
        amount: existing.amount,
        date: existing.date,
        isReservation: existing.isReservation,
        status: newStatus,
        imageUrl: existing.imageUrl,
      );

      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> fetchOrders() async {
    await Future.delayed(const Duration(seconds: 1));

    // Datos de ejemplo
    _orders.addAll([
      OrderItem(
        orderId: 'ORD001',
        productId: 'PROD001',
        productName: 'Smartphone XYZ',
        amount: 999.99,
        date: DateTime.now().subtract(const Duration(days: 1)),
        status: OrderStatus.delivered,
        imageUrl: 'https://placeholder.com/80x80',
      ),
      OrderItem(
        orderId: 'ORD002',
        productId: 'PROD002',
        productName: 'Laptop ABC',
        amount: 1499.99,
        date: DateTime.now().subtract(const Duration(days: 2)),
        isReservation: true,
        status: OrderStatus.pending,
        imageUrl: 'https://placeholder.com/80x80',
      ),
    ]);

    notifyListeners();
  }

  void clear() {
    _orders.clear();
    notifyListeners();
  }

  void addReservation(String productId) {}
}
