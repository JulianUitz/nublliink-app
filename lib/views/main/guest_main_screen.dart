// lib/views/main/guest_main_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import '../../utils/routes.dart';

class GuestMainScreen extends StatelessWidget {
  const GuestMainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: const Center(child: Text('Pantalla principal (Invitado)')),
      floatingActionButton: Consumer<CartProvider>(
        builder: (context, cart, _) => Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: FloatingActionButton(
            onPressed: () => Navigator.pushNamed(context, Routes.cart),
            child: const Icon(Icons.shopping_cart),
          ),
        ),
      ),
    );
  }
}
