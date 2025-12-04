import 'package:flutter/material.dart';

class MainScanScreen extends StatelessWidget {
  const MainScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Main Scan Screen'),
      ),
      body: const Center(
        child: Text('This is the Main Scan Screen'),
      ),
    );
  }
}
