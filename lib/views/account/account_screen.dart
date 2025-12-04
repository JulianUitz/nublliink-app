import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Asegúrate de que estas rutas sean correctas en tu proyecto
import '../../providers/auth_provider.dart';
import '../../services/session_manager.dart';
import '../../services/api_client_factory.dart';
import '../../utils/logger.dart';
import '../../utils/routes.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  // --- PALETA DE COLORES ---
  static const primary = Color(0xFF4338CA);
  static const textMain = Color(0xFF1F2937);
  static const textMuted = Color(0xFF9CA3AF);
  static const surfaceColor = Color(0xFFF9FAFB);

  bool _loading = false;
  bool _loadingHistory = false;
  List<dynamic> _purchases = [];

  @override
  void initState() {
    super.initState();
    // Cargar datos al iniciar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchMine();
      _fetchPurchases();
    });
  }

  Future<void> _fetchMine() async {
    setState(() => _loading = true);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    try {
      await auth.refreshMine();
    } catch (e) {
      Log.e('AccountScreen', 'Error fetching profile: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchPurchases() async {
    setState(() => _loadingHistory = true);
    try {
      final client = ApiClientFactory.createWithAuth();
      // Ajusta la ruta si tu backend usa otra (ej: /app/mobile/purchases)
      final response = await client.get('/purchases/history');

      if (response is Map && response['data'] is List) {
        if (mounted) setState(() => _purchases = response['data']);
      } else if (response is List) {
        if (mounted) setState(() => _purchases = response);
      }
    } catch (e) {
      Log.e('AccountScreen', 'Error loading purchases: $e');
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  String _initials(String? name, String id) {
    if (name == null || name.trim().isEmpty) {
      return id.isNotEmpty ? id[0].toUpperCase() : '?';
    }
    final parts = name.trim().split(' ');
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  String _formatDate(String raw) {
    try {
      final dt = DateTime.parse(raw);
      return "${dt.day}/${dt.month}/${dt.year}";
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;

    return Scaffold(
      backgroundColor: surfaceColor,
      appBar: AppBar(
        title: const Text(
          'Mi Perfil',
          style: TextStyle(color: textMain, fontWeight: FontWeight.bold),
        ),
        backgroundColor: surfaceColor,
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: false, // Ocultar flecha si es tab principal
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: textMain),
            onPressed: () {
              _fetchMine();
              _fetchPurchases();
            },
          )
        ],
      ),
      body: _loading && user == null
          ? const Center(child: CircularProgressIndicator(color: primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  // 1. HEADER DEL PERFIL
                  const SizedBox(height: 10),
                  Center(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: primary.withOpacity(0.2), width: 2),
                          ),
                          child: CircleAvatar(
                            radius: 50,
                            backgroundColor: primary.withOpacity(0.1),
                            child: Text(
                              _initials(user?.name, user?.id ?? ''),
                              style: const TextStyle(
                                fontSize: 32,
                                color: primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          user?.name ?? 'Invitado',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.email ?? 'Sin correo',
                          style: const TextStyle(
                            fontSize: 14,
                            color: textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: primary.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            (user?.role ?? 'Usuario').toUpperCase(),
                            style: const TextStyle(
                              color: primary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // 2. INFORMACIÓN PERSONAL
                  _SectionHeader("Información Personal"),
                  Container(
                    decoration: _cardDecoration(),
                    child: Column(
                      children: [
                        _ProfileTile(
                          icon: Icons.person_outline_rounded,
                          title: "Nombre de usuario",
                          value: user?.username ?? '-',
                        ),
                        const _Divider(),
                        _ProfileTile(
                          icon: Icons.phone_android_rounded,
                          title: "Teléfono",
                          value: user?.phone ?? '-',
                        ),
                        if (user?.store != null) ...[
                          const _Divider(),
                          _ProfileTile(
                            icon: Icons.store_mall_directory_outlined,
                            title: "Tienda Asociada",
                            value: (user!.store is Map &&
                                    user.store['name'] != null)
                                ? user.store['name'].toString()
                                : 'Ver detalles',
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 3. DETALLES DE CUENTA
                  if (user?.createdAt != null ||
                      user?.stripeCustomerId != null) ...[
                    _SectionHeader("Detalles de Cuenta"),
                    Container(
                      decoration: _cardDecoration(),
                      child: Column(
                        children: [
                          if (user?.createdAt != null)
                            _ProfileTile(
                              icon: Icons.calendar_today_rounded,
                              title: "Miembro desde",
                              value: _formatDate(user!.createdAt!),
                            ),
                          if (user?.stripeCustomerId != null) ...[
                            if (user?.createdAt != null) const _Divider(),
                            _ProfileTile(
                              icon: Icons.payment_rounded,
                              title: "ID de Cliente (Stripe)",
                              value: user!.stripeCustomerId!,
                              isMonospace: true,
                            ),
                          ]
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 4. HISTORIAL DE COMPRAS
                  _SectionHeader("Historial de Compras"),
                  Container(
                    height: 250, // Altura fija para scrollear
                    decoration: _cardDecoration(),
                    child: _loadingHistory
                        ? const Center(
                            child: CircularProgressIndicator(color: primary))
                        : _purchases.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    Icon(Icons.shopping_bag_outlined,
                                        size: 40, color: textMuted),
                                    SizedBox(height: 8),
                                    Text('No hay compras aún',
                                        style: TextStyle(color: textMuted)),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                itemCount: _purchases.length,
                                separatorBuilder: (ctx, i) => const _Divider(),
                                itemBuilder: (ctx, i) {
                                  final p = _purchases[i];
                                  if (p is! Map) return const SizedBox.shrink();

                                  final product =
                                      p['product']?.toString() ?? 'Producto';
                                  final store = p['store']?.toString() ?? '-';
                                  final total = p['total_price'];
                                  final totalStr = (total is num
                                          ? total
                                          : double.tryParse(total.toString()) ??
                                              0)
                                      .toStringAsFixed(2);
                                  final status = p['status']?.toString() ?? '-';
                                  final created =
                                      p['created_at']?.toString() ?? '';

                                  return ListTile(
                                    dense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 0),
                                    title: Text(product,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14)),
                                    subtitle: Text(
                                        '$store • ${_formatDate(created)}',
                                        style: const TextStyle(
                                            fontSize: 12, color: textMuted)),
                                    trailing: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text('\$$totalStr',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: textMain)),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: status.toLowerCase() ==
                                                    'completed'
                                                ? Colors.green.withOpacity(0.1)
                                                : Colors.orange
                                                    .withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            status.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: status.toLowerCase() ==
                                                      'completed'
                                                  ? Colors.green
                                                  : Colors.orange,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),

                  const SizedBox(height: 32),

                  // 5. BOTÓN CERRAR SESIÓN
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final yes = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Cerrar sesión'),
                            content:
                                const Text('¿Estás seguro que deseas salir?'),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancelar',
                                    style: TextStyle(color: textMuted)),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.redAccent,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                ),
                                child: const Text('Cerrar Sesión'),
                              ),
                            ],
                          ),
                        );

                        if (yes == true) {
                          if (!mounted) return;
                          await SessionManager().signOut(context);
                          if (!mounted) return;
                          Navigator.of(context).pushNamedAndRemoveUntil(
                              Routes.login, (route) => false);
                        }
                      },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text("Cerrar Sesión"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

// --- WIDGETS LOCALES ---

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 4),
        child: Text(title,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F2937))), // textMain hardcoded
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final bool isMonospace;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.value,
    this.isMonospace = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: const Color(0xFF4338CA)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF9CA3AF),
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    color: const Color(0xFF1F2937),
                    fontWeight: FontWeight.w600,
                    fontFamily: isMonospace ? 'monospace' : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6));
  }
}
