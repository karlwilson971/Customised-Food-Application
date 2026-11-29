import 'package:material_ui/material_ui.dart';

import '../../models/meal_request.dart';
import '../../services/payment_service.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';

/// Interactive Checkout & Escrow Payment bottom sheet for confirming a kitchen's offer.
Future<PaymentReceipt?> showCheckoutSheet(
  BuildContext context, {
  required MealRequest request,
  required KitchenOffer offer,
}) {
  return showModalBottomSheet<PaymentReceipt>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CheckoutSheet(request: request, offer: offer),
  );
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({required this.request, required this.offer});

  final MealRequest request;
  final KitchenOffer offer;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  PaymentMethodType _method = PaymentMethodType.applePay;
  final _cardNumberController = TextEditingController(text: '4242 4242 4242 4242');
  bool _isProcessing = false;

  late final CheckoutPriceBreakdown _breakdown =
      CheckoutPriceBreakdown.fromSubtotal(widget.offer.quotedPrice ?? 0);

  @override
  void dispose() {
    _cardNumberController.dispose();
    super.dispose();
  }

  Future<void> _payNow() async {
    String? last4;
    if (_method == PaymentMethodType.card) {
      final digits = _cardNumberController.text.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid card number.')),
        );
        return;
      }
      last4 = digits.substring(digits.length - 4);
    }

    setState(() => _isProcessing = true);
    final store = MealPrepScope.read(context);
    final receipt = await store.paymentGateway.authorizeAndCapture(
      requestId: widget.request.id,
      breakdown: _breakdown,
      method: _method,
      cardLast4: last4,
    );

    if (!mounted) return;
    Navigator.of(context).pop(receipt);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.acceptedBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    color: AppColors.accepted,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Confirm & Pay Escrow',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${widget.offer.kitchenName} • ${widget.offer.estimatedPrepMinutes ?? 0}m prep',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SurfaceCard(
              backgroundColor: AppColors.canvas,
              child: Column(
                children: [
                  _PriceRow(
                    'Kitchen Quote (${widget.request.mealCount} boxes)',
                    AppFormatters.currency(_breakdown.kitchenSubtotal),
                  ),
                  const SizedBox(height: 6),
                  _PriceRow(
                    'MacroPrep Platform Fee (5%)',
                    AppFormatters.currency(_breakdown.serviceFee),
                  ),
                  const SizedBox(height: 6),
                  _PriceRow(
                    'Chilled Delivery',
                    _breakdown.deliveryFee == 0
                        ? 'FREE'
                        : AppFormatters.currency(_breakdown.deliveryFee),
                    highlightValue: _breakdown.deliveryFee == 0,
                  ),
                  const SizedBox(height: 6),
                  _PriceRow(
                    'Estimated Tax',
                    AppFormatters.currency(_breakdown.tax),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
                  _PriceRow(
                    'Total Due',
                    AppFormatters.currency(_breakdown.total),
                    isBold: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Payment Method',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            RadioGroup<PaymentMethodType>(
              groupValue: _method,
              onChanged: (value) {
                if (value != null) setState(() => _method = value);
              },
              child: Column(
                children: [
                  for (final method in PaymentMethodType.values)
                    RadioListTile<PaymentMethodType>(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: method,
                      title: Text(
                        method.label,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_method == PaymentMethodType.card) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _cardNumberController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Card Number (Test Mode)',
                  prefixIcon: Icon(Icons.credit_card_rounded, size: 18),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accepted,
                ),
                onPressed: _isProcessing ? null : _payNow,
                icon: _isProcessing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.verified_user_outlined, size: 18),
                label: Text(
                  _isProcessing
                      ? 'Authorizing...'
                      : 'Pay ${AppFormatters.currency(_breakdown.total)} & Start Prep',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow(
    this.label,
    this.value, {
    this.isBold = false,
    this.highlightValue = false,
  });

  final String label;
  final String value;
  final bool isBold;
  final bool highlightValue;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14.5 : 13,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
              color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 15.5 : 13,
            fontWeight: isBold || highlightValue
                ? FontWeight.w800
                : FontWeight.w600,
            color: highlightValue ? AppColors.accepted : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
