// lib/views/product/ProductDetailScreen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
import 'package:nubliink/utils/routes.dart';
import '../../services/socket_service.dart';

// Keep track of which productIds we've already printed to avoid log spam.
final Set<String> _printedAnalysisIds = <String>{};

class ProductDetailScreen extends StatelessWidget {
  final String productId;
  final Map<String, dynamic>? analysis;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.analysis,
  });

  @override
  Widget build(BuildContext context) {
    // Print the raw `analysis` once per productId to help debugging the
    // presence/absence of numeric backend ids (id/product_id).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (analysis != null && !_printedAnalysisIds.contains(productId)) {
          final encoder = const JsonEncoder.withIndent('  ');
          final jsonStr = encoder.convert(analysis);
          // ignore: avoid_print
          debugPrint('[ProductDetail] analysis for $productId:\n$jsonStr');
          _printedAnalysisIds.add(productId);
        }
      } catch (e) {
        // ignore: avoid_print
        debugPrint(
            '[ProductDetail] failed to print analysis for $productId: $e');
        // ignore: avoid_print
        debugPrint(analysis.toString());
      }
    });
    // Paleta de colores consistente
    const primary = Color(0xFF4338CA);
    const textMain = Color(0xFF1F2937);
    const textMuted = Color(0xFF9CA3AF);
    const surfaceColor = Color(0xFFF9FAFB);

    // --- 1. LÓGICA INTELIGENTE DE DATOS ---
    final dynamic rawMaterials = analysis?['materials'];
    final dynamic rawStores = analysis?['stores'];

    // Materiales: Lista o null
    final List<String> materialsList =
        (rawMaterials is List) ? rawMaterials.whereType<String>().toList() : [];

    // Mensaje de error de materiales (si es texto)
    final String? materialsMessage =
        (rawMaterials is String) ? rawMaterials : null;

    // Tiendas: Lista parseada o vacía
    final List<_Store> parsedStores = (rawStores is List)
        ? rawStores
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .map((m) {
            int? storeId;
            if (m['id'] is num) {
              storeId = (m['id'] as num).toInt();
            } else if (m['store_id'] is num) {
              storeId = (m['store_id'] as num).toInt();
            } else if (m['id'] is String) {
              storeId = int.tryParse(m['id'] as String);
            }

            return _Store(
              id: storeId,
              businessName: (m['business_name'] ?? '') as String,
              address: (m['address'] ?? '') as String,
              latitude: m['latitude'] is num
                  ? (m['latitude'] as num).toDouble()
                  : (m['latitude'] is String
                      ? double.tryParse(m['latitude'] as String)
                      : null),
              longitude: m['longitude'] is num
                  ? (m['longitude'] as num).toDouble()
                  : (m['longitude'] is String
                      ? double.tryParse(m['longitude'] as String)
                      : null),
              products: _pickProducts(m['products'], storeId: storeId),
            );
          }).toList(growable: false)
        : [];

    // Si la app está en modo 'store' y existe un store activo cacheado, filtrar
    // las tiendas para presentar únicamente la tienda activa.
    final socketMode = SocketService().lastMode;
    int? activeStoreId = SocketService().lastActiveStoreId;
    List<_Store> storesList = parsedStores;
    try {
      if (socketMode != null && socketMode.toLowerCase() == 'store') {
        if (activeStoreId == null) {
          // Intentar leer cache si no está en memoria
          // (no await en build; usar el cached value if available)
          // getCachedActiveStoreId es async — si no está disponible asumimos parsedStores.
        }
        if (activeStoreId != null) {
          storesList =
              parsedStores.where((s) => s.id == activeStoreId).toList();
        }
      }
    } catch (_) {}

    // Mensaje de error de tiendas (si es texto)
    final String? storesMessage = (rawStores is String) ? rawStores : null;

    // Título e Imagen
    final title = (materialsList.isNotEmpty
            ? _capitalize(materialsList.first)
            : _pickString(
                analysis, ['name', 'title', 'productName', 'label'])) ??
        'Resultado del Análisis';

    final imageUrl = _pickString(analysis, ['imageUrl', 'image', 'photoUrl']);
    final source = _pickString(analysis, ['source']);

    // Cálculos de precio
    final allProducts =
        storesList.expand((s) => s.products).toList(growable: false);
    final minPrice = allProducts.isNotEmpty
        ? allProducts
            .map((p) => p.price)
            .whereType<double>()
            .fold<double>(double.infinity, (a, b) => a < b ? a : b)
        : null;
    final priceText = minPrice != null && minPrice != double.infinity
        ? '\$${minPrice.toStringAsFixed(2)}'
        : '';

    final available = (analysis?['available'] is bool)
        ? analysis!['available'] as bool
        : false;
    final message = _pickString(analysis, ['message']);

    return Scaffold(
      backgroundColor: surfaceColor,
      body: CustomScrollView(
        slivers: [
          // --- APP BAR CON IMAGEN Y BOTÓN DE RETROCESO ---
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            backgroundColor: primary,
            elevation: 0,
            // Botón de regreso personalizado y visible
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.white.withOpacity(0.9),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: Colors.black87, size: 20),
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Regresar',
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  imageUrl != null && imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildImagePlaceholder(
                              primary, materialsList, source),
                        )
                      : _buildImagePlaceholder(primary, materialsList, source),

                  // Gradiente inferior para transición suave
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.5)
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // --- CONTENIDO PRINCIPAL ---
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -20), // Subir un poco para efecto de capa
              child: Container(
                decoration: const BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Encabezado: Título y Precio
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: textMain,
                                    height: 1.1,
                                    letterSpacing: -0.5),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'SKU: $productId',
                                style: const TextStyle(
                                    color: textMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        if (priceText.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              priceText,
                              style: const TextStyle(
                                color: primary,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // 2. Alertas de Disponibilidad
                    if (!available || (message != null && message.isNotEmpty))
                      Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.orange.shade100),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                color: Colors.orange),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                message ??
                                    "Producto no disponible actualmente.",
                                style: TextStyle(
                                    color: Colors.orange.shade900,
                                    fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // 3. Etiquetas (Materiales)
                    if (materialsList.isNotEmpty ||
                        materialsMessage != null) ...[
                      const Text('Detectado por IA',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textMain)),
                      const SizedBox(height: 12),
                      if (materialsList.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: materialsList
                              .map((m) => Chip(
                                    avatar: Icon(Icons.auto_awesome,
                                        size: 14,
                                        color: primary.withOpacity(0.8)),
                                    label: Text(_capitalize(m)),
                                    backgroundColor: Colors.white,
                                    side:
                                        BorderSide(color: Colors.grey.shade200),
                                    labelStyle: const TextStyle(
                                        color: textMain,
                                        fontWeight: FontWeight.w500),
                                    elevation: 1,
                                    shadowColor: Colors.black.withOpacity(0.1),
                                  ))
                              .toList(),
                        ),
                      if (materialsMessage != null)
                        _buildInfoBox(materialsMessage, Icons.search_off),
                      const SizedBox(height: 32),
                    ],

                    // 4. Tiendas Encontradas
                    if (storesList.isNotEmpty || storesMessage != null) ...[
                      const Text('Opciones de Compra',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textMain)),
                      const SizedBox(height: 16),
                      if (storesList.isNotEmpty)
                        ...storesList.map((s) => _StoreCard(
                              store: s,
                              primary: primary,
                              textMain: textMain,
                              textMuted: textMuted,
                              productIdBase: productId,
                              imageUrl: imageUrl,
                              isStoreMode: (analysis != null &&
                                  (analysis?['mode'] == 'store' ||
                                      (analysis?['mode'] is String &&
                                          analysis?['mode']
                                                  .toString()
                                                  .toLowerCase() ==
                                              'store'))),
                            )),
                      if (storesMessage != null)
                        _buildInfoBox(
                            storesMessage, Icons.store_mall_directory_outlined),
                    ],

                    // Espacio extra al final para que no se tape con botones flotantes si los hubiera
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      // --- BARRA INFERIOR DE ACCIÓN ---
      bottomNavigationBar: allProducts.length == 1
          ? _buildSingleProductBottomBar(
              context, allProducts.first, primary, imageUrl, productId)
          : null,
    );
  }

  Widget _buildInfoBox(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey.shade400),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text, style: TextStyle(color: Colors.grey.shade600))),
        ],
      ),
    );
  }

  Widget _buildSingleProductBottomBar(BuildContext context, _Product p,
      Color primary, String? imageUrl, String baseId) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
          20, 16, 20, 32), // Padding extra abajo para iPhones nuevos
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, -5)),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: () => _addToCart(context, p, primary, imageUrl, baseId,
                  isReservation: false),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Comprar Ahora',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              onPressed: () => _addToCart(context, p, primary, imageUrl, baseId,
                  isReservation: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: primary,
                side: BorderSide(color: primary, width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Apartar',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  void _addToCart(BuildContext context, _Product p, Color primary,
      String? imgUrl, String baseId,
      {required bool isReservation}) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final pid = _buildProductId(baseId, p.name);
    // Prevent adding to cart if numeric backend ids are missing. This avoids
    // reaching the payment flow where the backend expects store_id/product_id.
    if (p.id == null || p.storeId == null) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Información incompleta'),
          content: const Text(
              'No es posible agregar este producto al carrito porque faltan los identificadores en la respuesta del servidor (product_id o store_id). Intenta nuevamente más tarde.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
      return;
    }

    cart.addItem(
      productId: pid,
      name: p.name,
      price: p.price ?? 0,
      imageUrl: imgUrl ?? '',
      isReservation: isReservation,
      backendProductId: p.id,
      storeId: p.storeId,
      onError: (msg) {
        // Show error to user if backend sync fails
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No fue posible sincronizar el carrito: $msg')));
      },
    );

    // Instead of navigating straight to payment, show a confirmation and
    // allow the user to go to the cart or continue shopping.
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        backgroundColor: Colors.white,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            if (imgUrl != null && imgUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  imgUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 48,
                    height: 48,
                    color: Colors.grey.shade100,
                    child: const Icon(Icons.image_not_supported, size: 20),
                  ),
                ),
              ),
            if (imgUrl != null && imgUrl.isNotEmpty) const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Producto agregado',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text('"${p.name}" se agregó al carrito',
                      style:
                          TextStyle(color: Colors.grey.shade800, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () {
                messenger.hideCurrentSnackBar();
                Navigator.pushNamed(context, Routes.cart);
              },
              style: TextButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Ver carrito'),
            ),
          ],
        ),
      ),
    );
  }

  // --- HELPERS ---

  Widget _buildImagePlaceholder(
      Color primary, List<String> materials, String? source) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, primary.withOpacity(0.7)],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              materials.isNotEmpty ? Icons.search : Icons.photo_camera,
              size: 64,
              color: Colors.white.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            if (source != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  source,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Helpers de lógica
  String? _pickString(Map<String, dynamic>? map, List<String> keys) {
    if (map == null) return null;
    for (final k in keys) {
      final v = map[k];
      if (v is String && v.trim().isNotEmpty) return v;
    }
    return null;
  }

  List<_Product> _pickProducts(dynamic v, {int? storeId}) {
    if (v is List) {
      return v
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .map((m) {
        int? pid;
        if (m['id'] is num) {
          pid = (m['id'] as num).toInt();
        } else if (m['product_id'] is num) {
          pid = (m['product_id'] as num).toInt();
        }

        return _Product(
          id: pid,
          storeId: storeId,
          name: (m['name'] ?? '') as String,
          price: m['price'] is num
              ? (m['price'] as num).toDouble()
              : (m['price'] is String
                  ? double.tryParse(m['price'] as String)
                  : null),
          stock: m['stock'] is num ? (m['stock'] as num).toInt() : null,
        );
      }).toList(growable: false);
    }
    return const [];
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  String _buildProductId(String base, String name) {
    final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return '${base}_$slug';
  }
}

// --- CLASES Y WIDGETS DE MODELO ---

class _Store {
  final int? id; // numeric backend store id
  final String businessName;
  final String address;
  final double? latitude;
  final double? longitude;
  final List<_Product> products;
  const _Store(
      {this.id,
      required this.businessName,
      required this.address,
      required this.latitude,
      required this.longitude,
      required this.products});
}

class _Product {
  final int? id; // numeric backend product id
  final int? storeId; // parent store id
  final String name;
  final double? price;
  final int? stock;
  const _Product(
      {this.id, this.storeId, required this.name, this.price, this.stock});
}

class _StoreCard extends StatelessWidget {
  final _Store store;
  final Color primary;
  final Color textMain;
  final Color textMuted;
  final String productIdBase;
  final String? imageUrl;
  final bool isStoreMode;

  const _StoreCard(
      {required this.store,
      required this.primary,
      required this.textMain,
      required this.textMuted,
      required this.productIdBase,
      required this.imageUrl,
      this.isStoreMode = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          // Header de la tienda
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.05),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.store_rounded, color: primary, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.businessName.isEmpty
                            ? (isStoreMode
                                ? 'Tienda actual'
                                : 'Tienda desconocida')
                            : store.businessName,
                        style: TextStyle(
                            color: textMain,
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                      if (store.businessName.isEmpty && isStoreMode)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            'Estás dentro del establecimiento',
                            style: TextStyle(color: textMuted, fontSize: 12),
                          ),
                        ),
                      if (store.address.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          store.address,
                          style: TextStyle(color: textMuted, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Lista de productos
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: store.products
                  .map((p) => _ProductRow(
                      product: p,
                      primary: primary,
                      textMain: textMain,
                      textMuted: textMuted,
                      productIdBase: productIdBase,
                      imageUrl: imageUrl))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final _Product product;
  final Color primary;
  final Color textMain;
  final Color textMuted;
  final String productIdBase;
  final String? imageUrl;

  const _ProductRow(
      {required this.product,
      required this.primary,
      required this.textMain,
      required this.textMuted,
      required this.productIdBase,
      required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final priceText =
        product.price != null ? '\$${product.price!.toStringAsFixed(2)}' : '—';

    String slug(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name,
                    style: TextStyle(
                        color: textMain,
                        fontWeight: FontWeight.w600,
                        fontSize: 15)),
                const SizedBox(height: 4),
                Text(priceText,
                    style: TextStyle(
                        color: primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
                if (product.stock != null)
                  Text('Stock: ${product.stock}',
                      style: TextStyle(color: textMuted, fontSize: 11)),
              ],
            ),
          ),

          // Botones de acción compactos
          Row(
            children: [
              _SmallActionButton(
                icon: Icons.shopping_cart_outlined,
                color: primary,
                isFilled: true,
                onTap: () => _goToPayment(context, false, slug),
              ),
              const SizedBox(width: 8),
              _SmallActionButton(
                icon: Icons.bookmark_border,
                color: primary,
                isFilled: false,
                onTap: () => _goToPayment(context, true, slug),
              ),
            ],
          )
        ],
      ),
    );
  }

  void _goToPayment(
      BuildContext context, bool isRes, String Function(String) slugFn) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final pid = '${productIdBase}_${slugFn(product.name)}';

    if (product.id == null || product.storeId == null) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Información incompleta'),
          content: const Text(
              'No es posible agregar este producto al carrito porque faltan los identificadores en la respuesta del servidor (product_id o store_id). Intenta nuevamente más tarde.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
      return;
    }

    cart.addItem(
      productId: pid,
      name: product.name,
      price: product.price ?? 0,
      imageUrl: imageUrl ?? '',
      isReservation: isRes,
      backendProductId: product.id,
      storeId: product.storeId,
      onError: (msg) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No fue posible sincronizar el carrito: $msg')));
      },
    );

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        backgroundColor: Colors.white,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            if (imageUrl != null && imageUrl!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  imageUrl!,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 48,
                    height: 48,
                    color: Colors.grey.shade100,
                    child: const Icon(Icons.image_not_supported, size: 20),
                  ),
                ),
              ),
            if (imageUrl != null && imageUrl!.isNotEmpty)
              const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Producto agregado',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text('"${product.name}" se agregó al carrito',
                      style:
                          TextStyle(color: Colors.grey.shade800, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: () {
                messenger.hideCurrentSnackBar();
                Navigator.pushNamed(context, Routes.cart);
              },
              style: TextButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Ver carrito'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final bool isFilled;
  final VoidCallback onTap;

  const _SmallActionButton(
      {required this.icon,
      required this.color,
      required this.isFilled,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isFilled ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isFilled ? null : Border.all(color: color.withOpacity(0.5)),
        ),
        child: Icon(icon, size: 20, color: isFilled ? Colors.white : color),
      ),
    );
  }
}
