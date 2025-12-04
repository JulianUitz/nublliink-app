// lib/views/payment/ConfirmationScreen.dart
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class ConfirmationScreen extends StatelessWidget {
  final bool isReservation;
  final String orderId;

  const ConfirmationScreen({
    super.key,
    this.isReservation = false,
    required this.orderId,
  });

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF111827);
    const textMuted = Color(0xFF6A688B);
    const bgColor = Color(0xFFF3F4F6);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              // Ícono de éxito
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  color: primary,
                  size: 40,
                ),
              ),
              const SizedBox(height: 24),

              // Mensaje principal
              Text(
                isReservation ? '¡Producto Apartado!' : '¡Pago Exitoso!',
                style: TextStyle(
                  color: textMain,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isReservation
                    ? 'Tu producto ha sido apartado exitosamente'
                    : 'Tu compra se ha procesado correctamente',
                style: TextStyle(
                  color: textMuted,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // QR Code
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    QrImageView(
                      data: orderId,
                      version: QrVersions.auto,
                      size: 200,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Orden #$orderId',
                      style: TextStyle(
                        color: textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),

              // Botones inferiores
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/main',
                    (route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Volver al Inicio'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pushNamed('/history');
                },
                style: TextButton.styleFrom(
                  foregroundColor: textMuted,
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Ver mis pedidos'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
