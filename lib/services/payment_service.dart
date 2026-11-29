import '../models/meal_request.dart';

enum PaymentMethodType {
  applePay('Apple Pay'),
  googlePay('Google Pay'),
  card('Credit / Debit Card');

  const PaymentMethodType(this.label);

  final String label;
}

class CheckoutPriceBreakdown {
  const CheckoutPriceBreakdown({
    required this.kitchenSubtotal,
    required this.serviceFee,
    required this.deliveryFee,
    required this.tax,
    required this.total,
  });

  final double kitchenSubtotal;
  final double serviceFee;
  final double deliveryFee;
  final double tax;
  final double total;

  /// Computes transparent UAE marketplace pricing (free delivery over AED 250, 5% VAT).
  factory CheckoutPriceBreakdown.fromSubtotal(double subtotal) {
    final service = double.parse((subtotal * 0.05).toStringAsFixed(2));
    final delivery = subtotal >= 250.0 ? 0.0 : 15.00;
    final tax = double.parse(((subtotal + service) * 0.05).toStringAsFixed(2));
    final total =
        double.parse((subtotal + service + delivery + tax).toStringAsFixed(2));
    return CheckoutPriceBreakdown(
      kitchenSubtotal: subtotal,
      serviceFee: service,
      deliveryFee: delivery,
      tax: tax,
      total: total,
    );
  }
}

/// Pluggable payment gateway abstraction.
///
/// Swap [SimulatedEscrowPaymentGateway] with a Stripe PaymentSheet adapter
/// when connecting live Stripe publishable & backend PaymentIntent keys.
abstract class PaymentGateway {
  Future<PaymentReceipt> authorizeAndCapture({
    required String requestId,
    required CheckoutPriceBreakdown breakdown,
    required PaymentMethodType method,
    String? cardLast4,
  });
}

class SimulatedEscrowPaymentGateway implements PaymentGateway {
  const SimulatedEscrowPaymentGateway({this.simulatedDelay = Duration.zero});

  final Duration simulatedDelay;

  @override
  Future<PaymentReceipt> authorizeAndCapture({
    required String requestId,
    required CheckoutPriceBreakdown breakdown,
    required PaymentMethodType method,
    String? cardLast4,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    final now = DateTime.now();
    final txCode =
        'MP-${now.millisecondsSinceEpoch.toString().substring(6)}-${requestId.replaceAll('req_', '').toUpperCase()}';
    final methodLabel = method == PaymentMethodType.card && cardLast4 != null
        ? 'Card •••• $cardLast4'
        : method.label;

    return PaymentReceipt(
      transactionId: txCode,
      methodLabel: methodLabel,
      subtotal: breakdown.kitchenSubtotal,
      serviceFee: breakdown.serviceFee,
      deliveryFee: breakdown.deliveryFee,
      tax: breakdown.tax,
      totalPaid: breakdown.total,
      paidAt: now,
    );
  }
}
