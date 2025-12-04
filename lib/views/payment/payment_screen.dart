import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_stripe/flutter_stripe.dart';
import '../../services/stripe_init.dart';
import 'package:provider/provider.dart';
import '../../providers/cart_provider.dart';
// payment_service import not needed here; we create PaymentMethod directly via Stripe
import '../../utils/app_theme.dart';
import '../../utils/routes.dart';
import 'package:flutter/material.dart' as material show Card;

/// 💳 PANTALLA: Pago - Selección de método de pago
/// Permite al usuario elegir entre "Pagar ahora" o "Apartado"
class PaymentScreen extends StatefulWidget {
  final String productId;
  final bool isReservation;
  final String? mode; // 'general' or 'store'
  final int? storeId; // numeric backend store id when in store mode

  const PaymentScreen({
    super.key,
    required this.productId,
    required this.isReservation,
    this.mode,
    this.storeId,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  // Prevent printing the same Stripe error repeatedly.
  bool _printedStripeError = false;

  // Estados para "Pagar ahora"
  String _selectedPaymentMethod = 'card'; // card, cash, transfer
  // Últimos datos del CardField (para validar que la tarjeta está completa)
  CardFieldInputDetails? _cardDetails;

  // Estados para "Apartado"
  double _downPaymentPercentage = 50.0; // Porcentaje de enganche
  int _installments = 4; // Número de parcialidades
  final _phoneController = TextEditingController();

  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // If there was a Stripe init error and we haven't printed it yet,
    // print it to the debug console once for easier diagnosis.
    if (StripeInit.lastError != null && !_printedStripeError) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Print to debug console.
        // ignore: avoid_print
        debugPrint('StripeInit.lastError: ${StripeInit.lastError}');
        if (mounted) setState(() => _printedStripeError = true);
      });
    }
    final cart = Provider.of<CartProvider>(context);
    final theme = Theme.of(context);
    final primary = theme.primaryColor;
    final textMain = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : AppTheme.textMain;
    final textMuted = AppTheme.textMuted;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Método de Pago'),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: textMain,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: primary,
          labelColor: primary,
          unselectedLabelColor: textMuted,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          tabs: const [
            Tab(
              icon: Icon(Icons.payment_rounded),
              text: 'Pagar ahora',
            ),
            Tab(
              icon: Icon(Icons.calendar_month_rounded),
              text: 'Apartado',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Resumen del carrito
          _buildCartSummary(cart, primary, textMain, textMuted),

          // Contenido de las tabs
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPayNowTab(primary, textMain, textMuted),
                _buildReservationTab(cart, primary, textMain, textMuted),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 📊 Widget: Resumen del carrito
  Widget _buildCartSummary(
    CartProvider cart,
    Color primary,
    Color textMain,
    Color textMuted,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.05),
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total a pagar',
                style: TextStyle(
                  color: textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '\$${cart.total.toStringAsFixed(2)} MXN',
                style: TextStyle(
                  color: textMain,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primary.withOpacity(0.3), width: 1),
            ),
            child: Row(
              children: [
                Icon(Icons.shopping_bag_rounded, size: 16, color: primary),
                const SizedBox(width: 6),
                Text(
                  '${cart.itemCount} producto${cart.itemCount != 1 ? 's' : ''}',
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 💳 Tab: Pagar ahora
  Widget _buildPayNowTab(Color primary, Color textMain, Color textMuted) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Selecciona tu método de pago',
            style: TextStyle(
              color: textMain,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          // Métodos de pago
          _buildPaymentMethodOption(
            icon: Icons.credit_card_rounded,
            title: 'Tarjeta de crédito/débito',
            value: 'card',
            primary: primary,
            textMain: textMain,
          ),
          const SizedBox(height: 12),
          _buildPaymentMethodOption(
            icon: Icons.money_rounded,
            title: 'Efectivo en tienda',
            value: 'cash',
            primary: primary,
            textMain: textMain,
          ),
          const SizedBox(height: 12),
          // Transfer option removed — payments by bank transfer are not used.

          // Formulario según el método seleccionado
          const SizedBox(height: 24),
          if (_selectedPaymentMethod == 'card')
            _buildCardForm(primary, textMain, textMuted)
          else if (_selectedPaymentMethod == 'cash')
            _buildCashInfo(primary, textMain, textMuted),

          const SizedBox(height: 24),
          // Botón de pago
          _buildPayButton(primary),
        ],
      ),
    );
  }

  /// 🏷️ Tab: Apartado
  Widget _buildReservationTab(
    CartProvider cart,
    Color primary,
    Color textMain,
    Color textMuted,
  ) {
    final total = cart.total;
    final downPayment = total * (_downPaymentPercentage / 100);
    final remaining = total - downPayment;
    final monthlyPayment = remaining / _installments;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Información del apartado
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [primary.withOpacity(0.1), primary.withOpacity(0.05)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: primary.withOpacity(0.2), width: 1),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: primary, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      '¿Qué es el apartado?',
                      style: TextStyle(
                        color: textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Reserva tu producto pagando un enganche y completa el pago en parcialidades. El producto se guarda hasta que termines de pagar.',
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Configurar enganche
          Text(
            'Enganche inicial',
            style: TextStyle(
              color: textMain,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          material.Card(
            elevation: 0,
            color: Colors.grey.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_downPaymentPercentage.toInt()}%',
                        style: TextStyle(
                          color: primary,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '\$${downPayment.toStringAsFixed(2)} MXN',
                        style: TextStyle(
                          color: textMain,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: _downPaymentPercentage,
                    min: 20,
                    max: 80,
                    divisions: 6,
                    activeColor: primary,
                    label: '${_downPaymentPercentage.toInt()}%',
                    onChanged: (value) {
                      setState(() {
                        _downPaymentPercentage = value;
                      });
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('20%',
                          style: TextStyle(color: textMuted, fontSize: 12)),
                      Text('80%',
                          style: TextStyle(color: textMuted, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Número de parcialidades

          const SizedBox(height: 24),

          // Resumen del plan
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Resumen del plan',
                  style: TextStyle(
                    color: textMain,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                _buildSummaryRow('Total del producto:',
                    '\$${total.toStringAsFixed(2)}', textMain, textMuted),
                const SizedBox(height: 12),
                _buildSummaryRow(
                    'Enganche hoy:',
                    '-\$${downPayment.toStringAsFixed(2)}',
                    Colors.green.shade700,
                    textMuted,
                    isHighlight: true),
                const Divider(height: 24),
                _buildSummaryRow('Restante:',
                    '\$${remaining.toStringAsFixed(2)}', textMain, textMuted),
                const SizedBox(height: 12),
                _buildSummaryRow(
                    'Pago mensual:',
                    '\$${monthlyPayment.toStringAsFixed(2)} x $_installments meses',
                    primary,
                    textMuted,
                    isHighlight: true),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Teléfono de contacto
          Text(
            'Teléfono de contacto',
            style: TextStyle(
              color: textMain,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              hintText: '55 1234 5678',
              prefixIcon: const Icon(Icons.phone_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Colors.grey.shade50,
            ),
          ),
          const SizedBox(height: 24),

          // Botón de apartar
          _buildReserveButton(primary),
        ],
      ),
    );
  }

  /// 🎯 Widget: Opción de método de pago
  Widget _buildPaymentMethodOption({
    required IconData icon,
    required String title,
    required String value,
    required Color primary,
    required Color textMain,
  }) {
    final isSelected = _selectedPaymentMethod == value;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedPaymentMethod = value;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? primary.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? primary : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? primary : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: textMain,
                  fontSize: 15,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: primary, size: 24),
          ],
        ),
      ),
    );
  }

  /// 💳 Widget: Formulario de tarjeta
  Widget _buildCardForm(Color primary, Color textMain, Color textMuted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Información de la tarjeta',
          style: TextStyle(
            color: textMain,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        // Usar CardField de Stripe para capturar datos de tarjeta de forma segura
        // En Web, mostrar mensaje ya que Stripe no es compatible
        if (kIsWeb)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Column(
              children: [
                Icon(Icons.info_outline,
                    color: Colors.orange.shade700, size: 32),
                const SizedBox(height: 12),
                Text(
                  'Pagos con tarjeta no disponibles en Web',
                  style: TextStyle(
                    color: Colors.orange.shade900,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Por favor usa la app móvil (iOS/Android) para procesar pagos con tarjeta.',
                  style: TextStyle(
                    color: textMuted,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          // Only show CardField when Stripe native SDK is initialized.
          (!StripeInit.initialized)
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Inicializando pasarela de pago...',
                              style: TextStyle(color: textMuted),
                            ),
                            const SizedBox(height: 6),
                            // If StripeInit captured a last error, show it to help
                            // debug why the native SDK didn't initialize.
                            if (StripeInit.lastError != null)
                              Text(
                                'Error: ${StripeInit.lastError}',
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontSize: 12,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          // Try to initialize again (useful if first attempt failed)
                          final ok = await StripeInit.ensureInitialized();
                          if (!ok) {
                            // Print the captured error to debug console for clarity
                            // and show a user-friendly dialog.
                            // ignore: avoid_print
                            debugPrint(
                                'StripeInit.ensureInitialized failed: ${StripeInit.lastError}');
                            _showErrorDialog(
                                'No fue posible inicializar Stripe. Reintenta más tarde.');
                          } else {
                            setState(() {});
                          }
                        },
                        child: const Text('Reintentar'),
                      )
                    ],
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: CardField(
                    onCardChanged: (card) {
                      // Guardar la última info del CardField para validar antes de crear el PaymentMethod
                      setState(() {
                        _cardDetails = card;
                      });
                    },
                    enablePostalCode: false,
                    style: TextStyle(color: textMain, fontSize: 16),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Número de tarjeta',
                      hintStyle: TextStyle(color: textMuted),
                    ),
                  ),
                ),
        const SizedBox(height: 12),
        if (!kIsWeb)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.lock_rounded, color: Colors.blue.shade700, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tu información está protegida con Stripe',
                    style: TextStyle(
                      color: Colors.blue.shade900,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// 💵 Widget: Información de pago en efectivo
  Widget _buildCashInfo(Color primary, Color textMain, Color textMuted) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.store_rounded,
                  color: Colors.orange.shade700, size: 24),
              const SizedBox(width: 12),
              Text(
                'Pago en tienda',
                style: TextStyle(
                  color: Colors.orange.shade900,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Genera tu código de pago y acude a la tienda seleccionada para completar tu compra en efectivo.',
            style: TextStyle(color: textMuted, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.qr_code_rounded, color: primary, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Se generará un código QR al confirmar',
                    style: TextStyle(color: textMain, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Transfer payment option removed intentionally (not used in product payments).

  ///  Widget: Opción de parcialidades
  // Widget _buildInstallmentOption(int months, Color primary, Color textMain) {
  //   final isSelected = _installments == months;

  //   return Expanded(
  //     child: InkWell(
  //       onTap: () {
  //         setState(() {
  //           _installments = months;
  //         });
  //       },
  //       borderRadius: BorderRadius.circular(12),
  //       child: Container(
  //         padding: const EdgeInsets.symmetric(vertical: 16),
  //         decoration: BoxDecoration(
  //           color: isSelected ? primary : Colors.grey.shade50,
  //           borderRadius: BorderRadius.circular(12),
  //           border: Border.all(
  //             color: isSelected ? primary : Colors.grey.shade300,
  //             width: isSelected ? 2 : 1,
  //           ),
  //         ),
  //         child: Column(
  //           children: [
  //             Text(
  //               '$months',
  //               style: TextStyle(
  //                 color: isSelected ? Colors.white : textMain,
  //                 fontSize: 24,
  //                 fontWeight: FontWeight.bold,
  //               ),
  //             ),
  //             const SizedBox(height: 4),
  //             Text(
  //               months == 1 ? 'mes' : 'meses',
  //               style: TextStyle(
  //                 color: isSelected ? Colors.white : textMain,
  //                 fontSize: 12,
  //               ),
  //             ),
  //           ],
  //         ),
  //       ),
  //     ),
  //   );
  // }

  /// 📊 Widget: Fila de resumen
  Widget _buildSummaryRow(
      String label, String value, Color valueColor, Color labelColor,
      {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: isHighlight ? 15 : 14,
            fontWeight: isHighlight ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: isHighlight ? 16 : 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  /// 💳 Widget: Botón de pagar
  Widget _buildPayButton(Color primary) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isProcessing ? null : _handlePayNow,
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          disabledBackgroundColor: Colors.grey.shade300,
        ),
        child: _isProcessing
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_rounded, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    _selectedPaymentMethod == 'card'
                        ? 'Pagar ahora'
                        : 'Generar código de pago',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// 🏷️ Widget: Botón de apartar
  Widget _buildReserveButton(Color primary) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isProcessing ? null : _handleReservation,
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          disabledBackgroundColor: Colors.grey.shade300,
        ),
        child: _isProcessing
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.bookmark_add_rounded, size: 24),
                  const SizedBox(width: 12),
                  const Text(
                    'Apartar producto',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// 💳 Acción: Procesar pago inmediato
  Future<void> _handlePayNow() async {
    // Solo procesar con tarjeta por ahora (los otros métodos siguen siendo simulación)
    if (_selectedPaymentMethod != 'card') {
      // Simulación para efectivo/transferencia
      setState(() => _isProcessing = true);
      await Future.delayed(const Duration(seconds: 2));
      setState(() => _isProcessing = false);
      if (mounted) {
        _showSuccessDialog('¡Código generado!',
            'Tu código de pago ha sido generado. Acude a la tienda para completar tu compra.');
      }
      return;
    }

    // En Web, Stripe no está disponible
    if (kIsWeb) {
      _showErrorDialog(
          'Pagos con tarjeta no disponibles en Web. Usa la app móvil (iOS/Android) para procesar pagos.');
      return;
    }

    // Pago con tarjeta usando Stripe (solo en móvil)
    setState(() => _isProcessing = true);

    // Ensure CardField has complete card data before attempting to create a PaymentMethod.
    if (_selectedPaymentMethod == 'card') {
      if (_cardDetails == null || _cardDetails?.complete != true) {
        setState(() => _isProcessing = false);
        _showErrorDialog(
            'Por favor ingresa los datos completos de la tarjeta antes de pagar.');
        return;
      }
    }

    try {
      final cart = Provider.of<CartProvider>(context, listen: false);
      if (cart.items.isEmpty) {
        setState(() => _isProcessing = false);
        _showErrorDialog(
            'Tu carrito está vacío. Agrega un producto antes de pagar.');
        return;
      }

      // For card payments: create a PaymentMethod with Stripe then call the
      // appropriate checkout endpoint on the CartProvider (general or store).
      if (_selectedPaymentMethod == 'card') {
        // Create PaymentMethod via Stripe
        final paymentMethod = await Stripe.instance.createPaymentMethod(
          params: const PaymentMethodParams.card(
            paymentMethodData: PaymentMethodData(),
          ),
        );
        final pmId = paymentMethod.id;

        // Decide which checkout to call based on widget.mode
        final mode = (widget.mode ?? 'general').toLowerCase();
        if (mode == 'store' && widget.storeId != null) {
          final res = await cart.checkoutStore(
              storeId: widget.storeId!, paymentMethodId: pmId);
          setState(() => _isProcessing = false);
          // Show success and navigate to confirmation if server returned id
          final orderId = (res is Map && (res['id'] ?? res['order_id']) != null)
              ? (res['id'] ?? res['order_id']).toString()
              : null;
          if (orderId != null) {
            Navigator.pushNamed(context, Routes.confirmation,
                arguments: {'orderId': orderId, 'isReservation': false});
          } else {
            _showSuccessDialog(
                'Pago exitoso', 'Tu compra se procesó correctamente.');
          }
        } else {
          // GENERAL mode: backend will process per-store PaymentIntents
          final res = await cart.checkoutGeneral(paymentMethodId: pmId);
          setState(() => _isProcessing = false);
          final orderId = (res is Map && (res['id'] ?? res['order_id']) != null)
              ? (res['id'] ?? res['order_id']).toString()
              : null;
          if (orderId != null) {
            Navigator.pushNamed(context, Routes.confirmation,
                arguments: {'orderId': orderId, 'isReservation': false});
          } else {
            _showSuccessDialog(
                'Pago exitoso', 'Tu compra se procesó correctamente.');
          }
        }
      } else {
        // Non-card payment (e.g., cash) -> treat as physical purchase or code
        final mode = (widget.mode ?? 'general').toLowerCase();
        if (mode == 'store' && widget.storeId != null) {
          await cart.checkoutPhysicalStore(storeId: widget.storeId!);
          setState(() => _isProcessing = false);
          _showSuccessDialog('Compra registrada',
              'Tu compra física fue registrada. Tienes 72 horas para recogerla.');
        } else {
          await cart.checkoutPhysical();
          setState(() => _isProcessing = false);
          _showSuccessDialog('Compra registrada',
              'Tu compra física fue registrada. Tienes 72 horas para recogerla.');
        }
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        _showErrorDialog('Error al procesar el pago: ${e.toString()}');
      }
    }
  }

  /// 🏷️ Acción: Procesar apartado
  Future<void> _handleReservation() async {
    // Validación de teléfono
    if (_phoneController.text.isEmpty) {
      _showErrorDialog('Por favor ingresa un teléfono de contacto');
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    // Simular procesamiento
    await Future.delayed(const Duration(seconds: 2));

    setState(() {
      _isProcessing = false;
    });

    if (mounted) {
      _showSuccessDialog('¡Producto apartado!',
          'Has apartado el producto exitosamente. Te contactaremos para coordinar los pagos.');
    }
  }

  /// ⚠️ Mostrar diálogo de error
  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.error_outline_rounded,
            color: Colors.red, size: 48),
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  /// ✅ Mostrar diálogo de éxito
  void _showSuccessDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: Icon(Icons.check_circle_rounded,
            color: Theme.of(context).primaryColor, size: 48),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Cerrar diálogo
              Navigator.pop(context); // Volver a pantalla anterior
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }
}
