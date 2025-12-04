// lib/views/main/main_screen.dart
import 'package:flutter/material.dart';
import 'package:nubliink/views/history/history_screen.dart';
import 'package:nubliink/views/scan/scan_view.dart';
import 'package:nubliink/views/store/store_info_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    ScanView(),
    HistoryScreen(),
    StoreInfoScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF111827);

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -5),
          )
        ]),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          selectedItemColor: primary,
          unselectedItemColor: textMain.withOpacity(0.4),
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.qr_code_scanner),
              label: 'Escanear',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history),
              label: 'Historial',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.store),
              label: 'Tienda',
            ),
          ],
        ),
      ),
    );
  }
}
