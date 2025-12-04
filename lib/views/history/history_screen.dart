import 'package:flutter/material.dart';
import '../../models/search_history.dart';
import '../../services/history_service.dart';
import '../../services/api_exception.dart';
import '../product/product_detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  final VoidCallback? onNavigateToScan;

  const HistoryScreen({super.key, this.onNavigateToScan});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  // Paleta de colores consistente
  static const primary = Color(0xFF4338CA);
  static const textMain = Color(0xFF1F2937);
  static const textMuted = Color(0xFF9CA3AF);
  static const surfaceColor = Color(0xFFF9FAFB);

  final HistoryService _historyService = HistoryService();

  bool _isLoading = false;
  String? _errorMessage;
  List<SearchHistory> _searches = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void didUpdateWidget(HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadHistory();
  }

  void refresh() {
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final searches = await _historyService.fetchUserHistory();
      if (mounted) {
        setState(() {
          _searches = searches;
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'No pudimos cargar tu historial reciente.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openSearchDetail(SearchHistory search) async {
    // Mostramos un indicador de carga rápido global o simplemente navegamos
    // Aquí mantenemos tu lógica original
    try {
      final detail = await _historyService.fetchSearchDetail(search.id);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreen(
              productId: search.id,
              analysis: detail,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cargar el detalle'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surfaceColor,
      // AppBar limpia y moderna
      appBar: AppBar(
        title: const Text(
          'Tu Actividad',
          style: TextStyle(
              color: textMain, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        backgroundColor: surfaceColor,
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05), blurRadius: 10),
                  ]),
              child:
                  const Icon(Icons.refresh_rounded, size: 20, color: primary),
            ),
            tooltip: 'Actualizar',
            onPressed: _loadHistory,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: primary));
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    if (_searches.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _loadHistory,
      color: primary,
      child: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: _searches.length,
        separatorBuilder: (context, index) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          final search = _searches[index];
          return _buildHistoryCard(search);
        },
      ),
    );
  }

  // --- TARJETA DE HISTORIAL MEJORADA ---
  Widget _buildHistoryCard(SearchHistory search) {
    // 1. Lógica de Tiempo
    final now = DateTime.now();
    final diff = now.difference(search.createdAt);
    String timeAgo;
    if (diff.inMinutes < 1)
      timeAgo = 'Ahora';
    else if (diff.inMinutes < 60)
      timeAgo = '${diff.inMinutes}m';
    else if (diff.inHours < 24)
      timeAgo = '${diff.inHours}h';
    else if (diff.inDays < 7)
      timeAgo = '${diff.inDays}d';
    else
      timeAgo = '${search.createdAt.day}/${search.createdAt.month}';

    // 2. Lógica de Título (Defensiva, igual que antes)
    final hasDetails = search.materials.isNotEmpty;
    final titleText = hasDetails
        ? search.materials
            .map((m) => m[0].toUpperCase() + m.substring(1))
            .join(', ')
        : 'Análisis de Imagen';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => _openSearchDetail(search),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // FOTO (Miniatura elegante)
                Hero(
                  tag: 'history_img_${search.id}',
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: Colors.grey.shade100,
                      border: Border.all(color: Colors.grey.shade200),
                      image: (search.imageUrl != null &&
                              search.imageUrl!.isNotEmpty)
                          ? DecorationImage(
                              image: NetworkImage(search.imageUrl!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: (search.imageUrl == null || search.imageUrl!.isEmpty)
                        ? Icon(Icons.image_not_supported_rounded,
                            color: textMuted.withOpacity(0.5))
                        : null,
                  ),
                ),

                const SizedBox(width: 16),

                // INFORMACIÓN
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Fila superior: Título y Fecha
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              titleText,
                              style: const TextStyle(
                                color: textMain,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            timeAgo,
                            style: const TextStyle(
                                color: textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Estado (Pill)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: hasDetails
                              ? (search.available
                                  ? Colors.green.shade50
                                  : Colors.orange.shade50)
                              : primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          hasDetails
                              ? (search.available ? 'Disponible' : 'Sin stock')
                              : 'Ver resultados',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: hasDetails
                                ? (search.available
                                    ? Colors.green.shade700
                                    : Colors.orange.shade800)
                                : primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Flecha sutil
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Colors.grey.shade300,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- ESTADOS VACÍOS Y ERRORES ---

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.history_toggle_off_rounded,
                  size: 64, color: primary.withOpacity(0.5)),
            ),
            const SizedBox(height: 24),
            const Text(
              'Sin actividad reciente',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: textMain),
            ),
            const SizedBox(height: 12),
            const Text(
              'Tus búsquedas aparecerán aquí.\n¡Escanea tu primer producto!',
              textAlign: TextAlign.center,
              style: TextStyle(color: textMuted, fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () {
                if (widget.onNavigateToScan != null) {
                  widget.onNavigateToScan!();
                } else if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              icon: const Icon(Icons.center_focus_strong),
              label: const Text("Escanear Ahora"),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 64, color: textMuted),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Ocurrió un error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: textMuted),
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: _loadHistory,
              icon: const Icon(Icons.refresh, color: primary),
              label: const Text('Reintentar', style: TextStyle(color: primary)),
            ),
          ],
        ),
      ),
    );
  }
}
