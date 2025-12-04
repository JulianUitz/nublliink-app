# Integración de Stripe para Pagos

## 📋 Resumen

Esta integración permite procesar pagos con tarjeta de crédito/débito a través de Stripe y luego enviar el `payment_method_id` al backend para completar la compra.

## 🔧 Configuración

### 1. Dependencias

Ya agregadas en `pubspec.yaml`:
```yaml
dependencies:
  flutter_stripe: ^11.1.0
```

### 2. Inicialización de Stripe

En `lib/main.dart`:
```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Configurar Stripe con tu publishable key
  Stripe.publishableKey = 'pk_test_51OrjP4KAVBBnYU5rayp1aHaSIVFy2VUeewmiXelq84RxUVhGdSc008W8Hk0rEaepVFeA5yozbAnwDOywKmb8urnZ00JNbZl0j1';
  
  runApp(const MyApp());
}
```

**⚠️ IMPORTANTE**: Esta es una clave de prueba. Para producción, usa tu clave real y guárdala de forma segura (variables de entorno, Firebase Remote Config, etc.).

## 🔄 Flujo de Pago

### Paso 1: Usuario ingresa datos de tarjeta

En `PaymentScreen`, usamos el widget `CardField` de Stripe que captura de forma segura:
- Número de tarjeta
- Fecha de expiración
- CVV

```dart
CardField(
  onCardChanged: (card) {
    // Stripe valida automáticamente
  },
  enablePostalCode: false,
)
```

### Paso 2: Crear PaymentMethod con Stripe

Cuando el usuario presiona "Pagar ahora", el `PaymentService` crea un PaymentMethod:

```dart
final paymentMethod = await Stripe.instance.createPaymentMethod(
  params: const PaymentMethodParams.card(
    paymentMethodData: PaymentMethodData(),
  ),
);

final paymentMethodId = paymentMethod.id; // pm_xxxxx
```

### Paso 3: Enviar al backend

Con el `payment_method_id` obtenido, se hace POST a `/app/purchase/`:

```dart
final payload = {
  'store_id': storeId,
  'product_id': productId,
  'quantity': quantity,
  'payment_method_id': paymentMethodId, // pm_xxxxx
};

final data = await _api.post('/app/purchase/', body: payload);
```

### Paso 4: Backend procesa el pago

Tu backend debe:
1. Recibir el `payment_method_id`
2. Usarlo con la API de Stripe (server-side) para crear un PaymentIntent o cobrar
3. Confirmar el pago
4. Retornar el resultado a la app

## 📱 Uso en la App

### En PaymentScreen

```dart
// Al presionar "Pagar ahora"
final paymentService = PaymentService();

final response = await paymentService.processPurchaseWithStripe(
  storeId: 3,        // ID de la tienda
  productId: 17,     // ID del producto
  quantity: 2,       // Cantidad
);

// Manejo de respuesta
if (response.containsKey('error')) {
  _showErrorDialog(response['error'].toString());
} else {
  _showSuccessDialog('¡Pago exitoso!', 
    'Orden ID: ${response['id']}');
}
```

## 🔐 Seguridad

✅ **Ventajas de usar Stripe**:
- Los datos de la tarjeta NUNCA pasan por tu servidor
- Stripe maneja la tokenización y encriptación
- Cumple con PCI DSS automáticamente
- Solo envías el `payment_method_id` al backend

❌ **Nunca hagas esto**:
- Enviar números de tarjeta completos al backend
- Guardar CVV o datos sensibles de tarjetas
- Usar claves secretas (secret key) en la app móvil

### ⚠️ Clave secreta (solo backend)

Si necesitas documentar tu clave secreta de prueba (`sk_test_...`) para uso en el backend, muéstrala SOLO en documentación interna o en variables de entorno del servidor. Nunca la incluyas en el código de la app móvil.

Ejemplo (NO almacenar en el repositorio público / móvil):

```text
REDACTED_SECRET_FOR_BACKEND
```

Usa esa clave solo en tu servidor para crear PaymentIntents, hacer cargos y manejar webhooks.

## 🧪 Pruebas

### Tarjetas de prueba de Stripe

| Número | Resultado |
|--------|-----------|
| `4242 4242 4242 4242` | Pago exitoso |
| `4000 0000 0000 9995` | Declinada por fondos insuficientes |
| `4000 0000 0000 0002` | Declinada genérica |

- **Fecha de expiración**: Cualquier fecha futura (ej: 12/25)
- **CVV**: Cualquier 3 dígitos (ej: 123)

## 📝 TODO

- [ ] Obtener `store_id` dinámicamente del contexto de la app
- [ ] Obtener `product_id` del producto actual en lugar de usar el ID hardcodeado
- [ ] Calcular `quantity` desde el carrito del usuario
- [ ] Manejar errores específicos de Stripe (tarjeta declinada, etc.)
- [ ] Agregar soporte para Apple Pay / Google Pay
- [ ] Implementar webhooks en el backend para confirmar pagos asíncronos

## 🐛 Debugging

Para ver logs del flujo de pago:
```dart
[PaymentService] Creando PaymentMethod con Stripe...
[PaymentService] PaymentMethod creado: pm_xxxxx
[PaymentService] Enviando POST /app/purchase/ con: {...}
[PaymentService] Respuesta del servidor: {...}
```

## 📚 Referencias

- [Documentación oficial de Stripe](https://stripe.com/docs)
- [flutter_stripe package](https://pub.dev/packages/flutter_stripe)
- [Stripe Testing Guide](https://stripe.com/docs/testing)
