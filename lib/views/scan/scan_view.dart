import 'dart:async';
import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/analyze_service.dart';
import '../../services/api_exception.dart';
import '../../services/socket_service.dart';
// import '../../config/app_config.dart'; // Descomenta si lo usas
import 'package:nubliink/views/product/product_detail_screen.dart';

class ScanView extends StatefulWidget {
  const ScanView({super.key});

  @override
  State<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<ScanView>
    with SingleTickerProviderStateMixin {
  // Paleta de colores
  static const primary = Color(0xFF4338CA);
  static const textMain = Color(0xFF1F2937);
  static const textMuted = Color(0xFF9CA3AF);
  static const surfaceColor = Color(0xFFF9FAFB);

  final ImagePicker _picker = ImagePicker();
  final AnalyzeService _analyzeService = AnalyzeService();

  XFile? _imageFile;
  bool _isBusy = false;
  bool _isUploading = false;
  String? _uploadResult;
  String? _uploadError;

  // Animación para el efecto de escaneo
  late AnimationController _scanController;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _pickFromCamera() async {
    await _pick(ImageSource.camera);
  }

  Future<void> _pickFromGallery() async {
    await _pick(ImageSource.gallery);
  }

  Future<void> _pick(ImageSource source) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 90,
        maxWidth: 1920,
      );

      if (file == null) return;

      setState(() {
        _imageFile = file;
        _uploadError = null;
        _uploadResult = null;
      });

      // Iniciar subida automática
      await _uploadImage(file);
    } catch (e) {
      _showSnack('Error al seleccionar imagen', isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _uploadImage(XFile file) async {
    if (_isUploading) return;

    setState(() {
      _isUploading = true;
      _uploadResult = null;
      _uploadError = null;
    });
    _scanController.repeat(reverse: true);

    try {
      // Determinar si estamos en modo 'store' y pasar el storeId al servidor
      int? activeStoreId;
      try {
        final mode = await SocketService().getCachedMode();
        if (mode != null && mode.toLowerCase() == 'store') {
          activeStoreId = await SocketService().getCachedActiveStoreId();
        }
      } catch (_) {}

      // Intentar leer la última ubicación cacheada y pasar lat/lng al servicio
      double? lat;
      double? lng;
      try {
        final loc = await SocketService().getCachedUserLocation();
        if (loc != null) {
          lat = loc['lat'];
          lng = loc['lng'];
        }
      } catch (_) {}

      final response = await _analyzeService.uploadPhoto(file,
          storeId: activeStoreId, lat: lat, lng: lng);

      if (mounted) {
        _scanController.stop();
        setState(() {
          _uploadResult = response['message'] ?? '¡Producto identificado!';
          _isUploading = false;
        });

        // Pausa visual
        await Future.delayed(const Duration(milliseconds: 800));

        // Derivar ID
        String? materialId;
        final mts = response['materials'];
        if (mts is List && mts.isNotEmpty) {
          final first = mts.first;
          if (first is String && first.trim().isNotEmpty) materialId = first;
        }

        final dynamic idCandidate = materialId ??
            response['source'] ??
            response['id'] ??
            response['_id'] ??
            response['productId'] ??
            'resultado';

        if (!mounted) return;

        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              productId: idCandidate.toString(),
              analysis: response,
            ),
          ),
        );
      }
    } catch (e) {
      _scanController.stop();
      String msg = 'Ocurrió un error inesperado';

      if (e is ApiException) {
        msg = e.message;
      } else if (e is TimeoutException) {
        msg = 'El servidor tardó mucho en responder.';
      }

      if (mounted) {
        setState(() {
          _uploadError = msg;
          _isUploading = false;
        });
        _showSnack(msg, isError: true);
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceColor,
      // Usamos resizeToAvoidBottomInset false para evitar overflow si sale teclado
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            // 1. HEADER
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Escanear Producto',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: textMain,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'IA Powered Search',
                        style: TextStyle(
                          fontSize: 14,
                          color: primary.withOpacity(0.8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10),
                        ]),
                    child: IconButton(
                      icon: const Icon(Icons.history, color: textMain),
                      onPressed: () {/* TODO: Nav to History */},
                    ),
                  )
                ],
              ),
            ),

            // 2. BARRA DE BÚSQUEDA (Decorativa)
            // Padding(
            //   padding: const EdgeInsets.symmetric(horizontal: 20),
            //   child: Container(
            //     decoration: BoxDecoration(
            //       color: Colors.white,
            //       borderRadius: BorderRadius.circular(16),
            //       boxShadow: [
            //         BoxShadow(
            //           color: primary.withOpacity(0.05),
            //           blurRadius: 20,
            //           offset: const Offset(0, 5),
            //         ),
            //       ],
            //     ),
            //     child: const TextField(
            //       decoration: InputDecoration(
            //         hintText: '',
            //         hintStyle: TextStyle(color: textMuted, fontSize: 14),
            //         prefixIcon: Icon(Icons.search_rounded, color: primary),
            //         border: InputBorder.none,
            //         contentPadding: EdgeInsets.symmetric(vertical: 16),
            //       ),
            //     ),
            //   ),
            // ),

            const SizedBox(height: 20),

            // 3. VISOR CENTRAL (Expanded para ocupar espacio disponible)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Center(
                  child: _buildScannerViewport(),
                ),
              ),
            ),

            // 4. TEXTO DE ESTADO
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _isUploading
                    ? const Text(
                        "Analizando imagen con IA...",
                        key: ValueKey('uploading'),
                        style: TextStyle(
                            color: primary, fontWeight: FontWeight.w600),
                      )
                    : _uploadError != null
                        ? Text(
                            "Intenta de nuevo con mejor luz",
                            key: const ValueKey('error'),
                            style: TextStyle(color: Colors.red),
                          )
                        : const Text(
                            "Asegura buena iluminación para mejores resultados",
                            key: ValueKey('hint'),
                            style: TextStyle(color: textMuted, fontSize: 12),
                          ),
              ),
            ),

            // 5. BOTONES DE ACCIÓN
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 20,
                      offset: Offset(0, -5)),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: _ActionButton(
                      icon: Icons.photo_library_rounded,
                      label: "Galería",
                      color: Colors.white,
                      textColor: textMain,
                      borderColor: Colors.grey.shade300,
                      onTap: _isUploading ? null : _pickFromGallery,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: _ActionButton(
                      icon: Icons.camera_alt_rounded,
                      label: "Tomar Foto",
                      color: primary,
                      textColor: Colors.white,
                      onTap: _isUploading ? null : _pickFromCamera,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerViewport() {
    return LayoutBuilder(builder: (context, constraints) {
      // Aseguramos que el visor no sea más grande que el ancho disponible
      // y mantenemos una proporción manejable
      double size = constraints.maxWidth;
      if (size > constraints.maxHeight) size = constraints.maxHeight * 0.9;

      return Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size * 1.1,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: primary.withOpacity(0.1),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: _imageFile != null
                ? (kIsWeb
                    ? Image.network(_imageFile!.path, fit: BoxFit.cover)
                    : Image.file(File(_imageFile!.path), fit: BoxFit.cover))
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.05),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.center_focus_strong_rounded,
                            size: 64, color: primary.withOpacity(0.4)),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Sube una foto del producto",
                        style: TextStyle(
                            color: textMuted.withOpacity(0.7),
                            fontWeight: FontWeight.w500),
                      )
                    ],
                  ),
          ),
          if (_isUploading)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AnimatedBuilder(
                  animation: _scanController,
                  builder: (context, child) {
                    return FractionallySizedBox(
                      heightFactor: 0.05,
                      alignment: Alignment(0, _scanController.value * 2 - 1),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              primary.withOpacity(0),
                              primary.withOpacity(0.8),
                              primary.withOpacity(0),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (_uploadResult != null && !_isUploading)
            Container(
              width: size,
              height: size * 1.1,
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.green, width: 2),
              ),
              child: const Center(
                child: CircleAvatar(
                  backgroundColor: Colors.white,
                  radius: 30,
                  child: Icon(Icons.check, color: Colors.green, size: 32),
                ),
              ),
            ),
          if (!_isUploading && _uploadResult == null)
            Positioned.fill(child: _buildCornerHighlights()),
        ],
      );
    });
  }

  Widget _buildCornerHighlights() {
    const double size = 30;
    const double thickness = 4;
    const color = primary;

    return Stack(
      children: [
        // Top Left
        Positioned(
            top: 20,
            left: 20,
            child: Container(
                width: size,
                height: thickness,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        Positioned(
            top: 20,
            left: 20,
            child: Container(
                width: thickness,
                height: size,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        // Top Right
        Positioned(
            top: 20,
            right: 20,
            child: Container(
                width: size,
                height: thickness,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        Positioned(
            top: 20,
            right: 20,
            child: Container(
                width: thickness,
                height: size,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        // Bottom Left
        Positioned(
            bottom: 20,
            left: 20,
            child: Container(
                width: size,
                height: thickness,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        Positioned(
            bottom: 20,
            left: 20,
            child: Container(
                width: thickness,
                height: size,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        // Bottom Right
        Positioned(
            bottom: 20,
            right: 20,
            child: Container(
                width: size,
                height: thickness,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
        Positioned(
            bottom: 20,
            right: 20,
            child: Container(
                width: thickness,
                height: size,
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(4)))),
      ],
    );
  }
}

// --- WIDGET CORREGIDO SIN EL ERROR DE ASSERTION ---
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final Color? borderColor;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    this.onTap,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      // ERROR CORREGIDO: Eliminé 'borderRadius' aquí porque ya está definido dentro de 'shape'
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: borderColor != null
            ? BorderSide(color: borderColor!)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: textColor),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
