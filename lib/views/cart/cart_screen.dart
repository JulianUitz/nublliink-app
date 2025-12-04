import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../utils/routes.dart';
import '../../services/socket_service.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({Key? key}) : super(key: key);

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _isProcessing = false;
  String? _socketMode;
  List<Map<String, dynamic>> _nearbyStores = [];
  StreamSubscription<dynamic>? _modeSub;

  void _showLoading() => setState(() => _isProcessing = true);
  void _hideLoading() => setState(() => _isProcessing = false);

  Future<void> _showStyledDialog({
    required String title,
    required String content,
    String? okLabel,
    VoidCallback? onOk,
    IconData? icon,
  }) async {
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'dialog',
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, a, aa) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: MediaQuery.of(ctx).size.width * 0.85,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Theme.of(ctx).cardColor,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.12), blurRadius: 12)
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null)
                    Icon(icon, size: 48, color: Theme.of(ctx).primaryColor),
                  const SizedBox(height: 8),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(content, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancelar'),
                      ),
                      if (okLabel != null)
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            if (onOk != null) onOk();
                          },
                          child: Text(okLabel),
                        ),
                    ],
                  )
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _ensureSocketSubscription() {
    if (_modeSub != null) return;
    try {
      SocketService().connect();
      _modeSub = SocketService().onModeChange.listen(_handleSocketPayload);

      SocketService().getCachedMode().then((m) {
        if (mounted && m != null) setState(() => _socketMode = m);
      });
      SocketService().getCachedNearbyStores().then((s) {
        if (mounted && s.isNotEmpty) setState(() => _nearbyStores = s);
      });
    } catch (_) {}
  }

  Future<void> _handleSocketPayload(dynamic raw) async {
    if (raw == null) return;
    dynamic payload = raw;
    if (payload is String) {
      try {
        payload = json.decode(payload);
      } catch (_) {}
    }
    if (payload is List && payload.isNotEmpty) payload = payload[0];
    if (payload is! Map) return;

    try {
      String? mode;
      if (payload.containsKey('mode')) mode = payload['mode']?.toString();
      if (mode == null && payload.containsKey('type'))
        mode = payload['type']?.toString();
      if (mode != null && mounted)
        setState(() => _socketMode = mode?.toLowerCase());

      dynamic storesJson =
          payload['stores'] ?? payload['nearby'] ?? payload['stores_nearby'];
      List<Map<String, dynamic>> nearby = [];
      if (storesJson is List) {
        for (var e in storesJson) {
          if (e is Map) nearby.add(Map<String, dynamic>.from(e));
        }
      }
      if (nearby.isNotEmpty && mounted) setState(() => _nearbyStores = nearby);
    } catch (_) {}
  }

  Future<void> _handlePhysicalCheckout(CartProvider provider,
      {required String mode, int? storeId}) async {
    _showLoading();
    try {
      if (mode == 'store' && storeId != null) {
        await provider.checkoutPhysicalStore(storeId: storeId);
      } else {
        await provider.checkoutPhysical();
      }
      _hideLoading();
      await _showStyledDialog(
        title: 'Compra registrada',
        content:
            'Tu compra física fue registrada. Tienes 72 horas para recogerla.',
        okLabel: 'OK',
        icon: Icons.check_circle_outline,
      );
    } catch (e) {
      _hideLoading();
      // Attempt to extract server details if available
      final msg = e is Exception ? e.toString() : 'Error desconocido';
      await _showStyledDialog(
        title: 'Error en el pago',
        content: msg,
        okLabel: 'Cerrar',
        icon: Icons.error_outline,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // ensure we subscribe to socket updates lazily
    _ensureSocketSubscription();
    final cart = Provider.of<CartProvider>(context);
    final theme = Theme.of(context);
    final primary = theme.primaryColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Carrito'),
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : Colors.black87,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: CircleAvatar(
            backgroundColor: Colors.white.withOpacity(0.9),
            child: IconButton(
              icon: Icon(Icons.arrow_back_rounded,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                  size: 20),
              onPressed: () => Navigator.pop(context),
              tooltip: 'Regresar',
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // Banner de modo tienda eliminado (era solo para debug)
                Expanded(
                  child: cart.items.isEmpty
                      ? Center(
                          child: Text('Tu carrito está vacío',
                              style: TextStyle(color: Colors.grey.shade600)),
                        )
                      : ListView(
                          children: cart.items.values.map((item) {
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              elevation: 2,
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: item.imageUrl.isNotEmpty
                                          ? Image.network(item.imageUrl,
                                              width: 76,
                                              height: 76,
                                              fit: BoxFit.cover)
                                          : Container(
                                              width: 76,
                                              height: 76,
                                              color: Colors.grey.shade100,
                                              child: const Icon(
                                                  Icons.image_not_supported),
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(item.name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600)),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Chip(
                                                  label: Text(
                                                      '\$${item.price.toStringAsFixed(2)}'),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const Spacer(),
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.grey.shade100,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Row(
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(
                                                          Icons.remove,
                                                          size: 18),
                                                      onPressed: () async {
                                                        final newQty =
                                                            (item.quantity - 1)
                                                                .clamp(0, 999);
                                                        final provider = Provider
                                                            .of<CartProvider>(
                                                                context,
                                                                listen: false);
                                                        await provider
                                                            .updateQuantity(
                                                                item.productId,
                                                                newQty,
                                                                onError: (msg) {
                                                          ScaffoldMessenger.of(
                                                                  context)
                                                              .showSnackBar(SnackBar(
                                                                  content: Text(
                                                                      'Error: $msg')));
                                                        });
                                                      },
                                                    ),
                                                    Text('${item.quantity}',
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    IconButton(
                                                      icon: const Icon(
                                                          Icons.add,
                                                          size: 18),
                                                      onPressed: () async {
                                                        final newQty =
                                                            (item.quantity + 1)
                                                                .clamp(0, 999);
                                                        final provider = Provider
                                                            .of<CartProvider>(
                                                                context,
                                                                listen: false);
                                                        await provider
                                                            .updateQuantity(
                                                                item.productId,
                                                                newQty,
                                                                onError: (msg) {
                                                          ScaffoldMessenger.of(
                                                                  context)
                                                              .showSnackBar(SnackBar(
                                                                  content: Text(
                                                                      'Error: $msg')));
                                                        });
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              )
                                            ],
                                          )
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () async {
                                        final provider =
                                            Provider.of<CartProvider>(context,
                                                listen: false);
                                        await provider.removeItem(
                                            item.productId, onError: (msg) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content:
                                                      Text('Error: $msg')));
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.03), blurRadius: 10)
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Total',
                              style: TextStyle(color: Colors.grey.shade600)),
                          const SizedBox(height: 6),
                          Text('\$${cart.total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      ElevatedButton(
                        onPressed: cart.items.isEmpty || _isProcessing
                            ? null
                            : () async {
                                // Decide mode and show payment options
                                final mode =
                                    (await SocketService().getCachedMode()) ??
                                        'general';

                                // determine storeId if all items belong to the same store
                                final storeIds = cart.items.values
                                    .map((i) => i.storeId)
                                    .toSet();
                                final singleStoreId = (storeIds.length == 1)
                                    ? storeIds.first
                                    : null;

                                showModalBottomSheet(
                                    context: context,
                                    shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(16))),
                                    backgroundColor: Theme.of(context)
                                        .scaffoldBackgroundColor,
                                    builder: (_) {
                                      final totalStr =
                                          '\$${cart.total.toStringAsFixed(2)}';
                                      return SafeArea(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 12),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Center(
                                                child: Container(
                                                  width: 40,
                                                  height: 4,
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey.shade300,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  const Text('Pagar',
                                                      style: TextStyle(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.bold)),
                                                  Text(totalStr,
                                                      style: TextStyle(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Theme.of(
                                                                  context)
                                                              .primaryColor)),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text('Elige el método de pago',
                                                  style: TextStyle(
                                                      color: Colors
                                                          .grey.shade600)),
                                              const SizedBox(height: 12),

                                              // Stripe / Card option
                                              Card(
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12)),
                                                elevation: 1,
                                                child: ListTile(
                                                  leading: CircleAvatar(
                                                    backgroundColor:
                                                        Theme.of(context)
                                                            .primaryColor,
                                                    child: const Icon(
                                                      Icons.credit_card,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  title: const Text(
                                                    'Pagar con tarjeta',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                  subtitle: const Text(
                                                      'Paga ahora con tu tarjeta (Stripe)'),
                                                  trailing: const Icon(
                                                    Icons.chevron_right,
                                                  ),
                                                  onTap: () {
                                                    Navigator.pop(context);
                                                    Navigator.pushNamed(
                                                        context, Routes.payment,
                                                        arguments: {
                                                          'mode': mode,
                                                          'storeId':
                                                              singleStoreId,
                                                        });
                                                  },
                                                ),
                                              ),
                                              const SizedBox(height: 10),

                                              // Physical / Pickup option
                                              Card(
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12)),
                                                elevation: 1,
                                                child: ListTile(
                                                  leading: CircleAvatar(
                                                    backgroundColor:
                                                        Colors.orange.shade100,
                                                    child: const Icon(
                                                      Icons.store,
                                                      color: Colors.orange,
                                                    ),
                                                  ),
                                                  title: const Text(
                                                    'Pago físico (Recoger)',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                  subtitle: const Text(
                                                      'Registrar compra para recoger en tienda (72h)'),
                                                  trailing: const Icon(
                                                    Icons.chevron_right,
                                                  ),
                                                  onTap: () async {
                                                    Navigator.pop(context);
                                                    if (mode == 'store' &&
                                                        singleStoreId == null) {
                                                      // ambiguous store
                                                      await _showStyledDialog(
                                                        title:
                                                            'Tienda no identificada',
                                                        content:
                                                            'En modo tienda, el carrito debe contener sólo productos de la tienda actual.',
                                                        okLabel: 'OK',
                                                        icon: Icons.store,
                                                      );
                                                      return;
                                                    }
                                                    await _handlePhysicalCheckout(
                                                        cart,
                                                        mode: mode,
                                                        storeId: singleStoreId);
                                                  },
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                            ],
                                          ),
                                        ),
                                      );
                                    });
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Pagar',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      )
                    ],
                  ),
                )
              ],
            ),
          ),
          // Processing overlay
          if (_isProcessing)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.35),
                child: const Center(
                  child: SizedBox(
                    width: 110,
                    height: 110,
                    child: Card(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12))),
                      child: Padding(
                        padding: EdgeInsets.all(18.0),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _modeSub?.cancel();
    super.dispose();
  }
}
