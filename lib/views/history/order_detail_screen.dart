// lib/views/history/OrderDetailScreen.dart
import 'package:flutter/material.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    // Paleta de colores (mover a theme más tarde)
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF111827);
    const textMuted = Color(0xFF6A688B);
    const bgColor = Color(0xFFF3F4F6);

    // Estado del pedido (simulado)
    final isReservation = orderId.startsWith('2'); // Solo para demo
    final isPaid = orderId.length > 5; // Demo: orderId más largos son pagados
    final isDelivered = false;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text('Pedido #$orderId'),
        backgroundColor: Colors.white,
        foregroundColor: textMain,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              // TODO: Compartir detalles del pedido
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Estado del pedido
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Estado del Pedido',
                    style: TextStyle(
                      color: textMain,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 90, // Altura fija para el indicador de estado
                    child: Row(
                      children: [
                        _buildStatusStep(
                          isCompleted: true,
                          isActive: !isPaid && !isDelivered,
                          icon: Icons.receipt_long,
                          label: isReservation ? 'Apartado' : 'Ordenado',
                          primary: primary,
                          textMain: textMain,
                          textMuted: textMuted,
                        ),
                        Expanded(
                          child: _buildStatusStep(
                            isCompleted: isPaid,
                            isActive: isPaid && !isDelivered,
                            icon: Icons.payment,
                            label: 'Pagado',
                            primary: primary,
                            textMain: textMain,
                            textMuted: textMuted,
                          ),
                        ),
                        _buildStatusStep(
                          isCompleted: isDelivered,
                          isActive: isPaid && isDelivered,
                          icon: Icons.inventory,
                          label: 'Entregado',
                          primary: primary,
                          textMain: textMain,
                          textMuted: textMuted,
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Detalles del producto
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Producto',
                    style: TextStyle(
                      color: textMain,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // Imagen del producto
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: const DecorationImage(
                            image:
                                NetworkImage('https://placeholder.com/80x80'),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nombre del Producto',
                              style: TextStyle(
                                color: textMain,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'SKU: ABC123',
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '\$999.99',
                              style: TextStyle(
                                color: primary,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      bottomNavigationBar: !isPaid
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      '/payment',
                      arguments: {'productId': orderId},
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Pagar Ahora',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildStatusStep({
    required bool isCompleted,
    required bool isActive,
    required IconData icon,
    required String label,
    required Color primary,
    required Color textMain,
    required Color textMuted,
    bool isLast = false,
  }) {
    final color = isCompleted
        ? primary
        : isActive
            ? primary
            : textMuted.withOpacity(0.3);

    return Row(
      children: [
        // Estado con ícono y texto
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isCompleted || isActive
                    ? color.withOpacity(0.1)
                    : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: color,
                  width: 2,
                ),
              ),
              child: Icon(
                isCompleted ? Icons.check : icon,
                color: color,
                size: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: isActive ? textMain : textMuted,
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ],
        ),
        // Línea de conexión (solo si no es el último)
        if (!isLast)
          Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: color.withOpacity(0.3),
            ),
          ),
      ],
    );
  }
}
