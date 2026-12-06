import 'package:material_ui/material_ui.dart';

import '../../data/food_catalog.dart';
import '../../models/food_item.dart';
import '../../models/macro_nutrients.dart';
import '../../models/meal_request.dart';
import '../../services/offer_pricing_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/macro_summary_card.dart';

class AcceptDecisionInput {
  const AcceptDecisionInput({
    required this.quotedPrice,
    required this.estimatedPrepMinutes,
    required this.kitchenNote,
  });

  final double quotedPrice;
  final int estimatedPrepMinutes;
  final String kitchenNote;
}

class CounterOfferInput {
  const CounterOfferInput({
    required this.proposedMeals,
    required this.quotedPrice,
    required this.estimatedPrepMinutes,
    required this.kitchenNote,
  });

  final List<CustomMeal> proposedMeals;
  final double quotedPrice;
  final int estimatedPrepMinutes;
  final String kitchenNote;
}

class DeclineDecisionInput {
  const DeclineDecisionInput({
    required this.reason,
    required this.kitchenNote,
  });

  final String reason;
  final String kitchenNote;
}

Future<AcceptDecisionInput?> showAcceptRequestSheet(
  BuildContext context, {
  required MealRequest request,
}) {
  return showModalBottomSheet<AcceptDecisionInput>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AcceptRequestSheet(request: request),
  );
}

class _AcceptRequestSheet extends StatefulWidget {
  const _AcceptRequestSheet({required this.request});

  final MealRequest request;

  @override
  State<_AcceptRequestSheet> createState() => _AcceptRequestSheetState();
}

class _AcceptRequestSheetState extends State<_AcceptRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  late final OfferPriceEstimate _estimate;
  late final TextEditingController _priceController;
  late final TextEditingController _prepMinsController;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _estimate = OfferPricingService.estimateRequest(widget.request);
    final suggestedPrice = _estimate.suggestedTotal.toStringAsFixed(2);
    final suggestedMins = (25 + widget.request.mealCount * 6).toString();
    _priceController = TextEditingController(text: suggestedPrice);
    _prepMinsController = TextEditingController(text: suggestedMins);
  }

  @override
  void dispose() {
    _priceController.dispose();
    _prepMinsController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      AcceptDecisionInput(
        quotedPrice: double.parse(_priceController.text.trim()),
        estimatedPrepMinutes: int.parse(_prepMinsController.text.trim()),
        kitchenNote: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
                      Icons.check_circle_rounded,
                      color: AppColors.accepted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Accept & Send Quote',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '${widget.request.distinctMealCount} meal${widget.request.distinctMealCount == 1 ? '' : 's'} • ${widget.request.mealCount} box${widget.request.mealCount == 1 ? '' : 'es'} (${widget.request.totalBatchWeightGrams.round()}g) • ${AppFormatters.shortDate(widget.request.deliveryDate)}',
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
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.acceptedBg.withAlpha(140),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.accepted.withAlpha(80)),
                ),
                child: Text(
                  'Matched to request (${widget.request.mealCount} box${widget.request.mealCount == 1 ? '' : 'es'}, ${widget.request.totalBatchWeightGrams.round()}g): '
                  'Fair UAE estimate ${AppFormatters.currency(_estimate.minFairTotal)} – ${AppFormatters.currency(_estimate.maxFairTotal)} '
                  '(~${AppFormatters.currency(_estimate.averagePerBox)}/box).',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accepted,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Total Price Quote (AED)',
                        prefixText: 'AED ',
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Enter valid price';
                        }
                        if (_estimate.isExcessive(parsed)) {
                          return 'Max ${AppFormatters.currency(_estimate.maxAllowedTotal)} for this order';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _prepMinsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Prep Time (mins)',
                        suffixText: 'min',
                      ),
                      validator: (v) {
                        final parsed = int.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Enter valid mins';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Chef Note to Customer (optional)',
                  hintText:
                      'e.g., Ingredients confirmed. All proteins will be weighed post-cook.',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accepted,
                  ),
                  onPressed: _confirm,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Send Quote to Customer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a sheet for a Cloud Kitchen to propose adjusted grams/substitutions + price.
Future<CounterOfferInput?> showCounterOfferSheet(
  BuildContext context, {
  required MealRequest request,
}) {
  return showModalBottomSheet<CounterOfferInput>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CounterOfferSheet(request: request),
  );
}

class _CounterOfferSheet extends StatefulWidget {
  const _CounterOfferSheet({required this.request});

  final MealRequest request;

  @override
  State<_CounterOfferSheet> createState() => _CounterOfferSheetState();
}

class _CounterOfferSheetState extends State<_CounterOfferSheet> {
  final _formKey = GlobalKey<FormState>();
  late List<CustomMeal> _proposedMeals;
  late final TextEditingController _priceController;
  late final TextEditingController _prepMinsController;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _proposedMeals = widget.request.meals
        .map((m) => m.copyWith(items: List<FoodItem>.from(m.items)))
        .toList();
    final estimate = OfferPricingService.estimateMeals(_proposedMeals);
    _priceController = TextEditingController(
      text: estimate.suggestedTotal.toStringAsFixed(2),
    );
    _prepMinsController = TextEditingController(
      text: (25 + widget.request.mealCount * 6).toString(),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    _prepMinsController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  MacroNutrients get _proposedAvgMacros {
    final totalBoxes =
        _proposedMeals.fold<int>(0, (sum, m) => sum + m.quantity);
    if (totalBoxes <= 0) return MacroNutrients.zero;
    final total = _proposedMeals.fold<MacroNutrients>(
      MacroNutrients.zero,
      (sum, m) => sum + m.totalBatchMacros,
    );
    return total.scale(1.0 / totalBoxes);
  }

  void _adjustGrams(int mealIndex, int itemIndex, double delta) {
    setState(() {
      final meal = _proposedMeals[mealIndex];
      final updatedItems = List<FoodItem>.from(meal.items);
      final item = updatedItems[itemIndex];
      updatedItems[itemIndex] =
          item.withPortionGrams((item.portionGrams + delta).clamp(10, 600));
      _proposedMeals[mealIndex] = meal.copyWith(items: updatedItems);
      final updatedEstimate = OfferPricingService.estimateMeals(_proposedMeals);
      _priceController.text = updatedEstimate.suggestedTotal.toStringAsFixed(2);
    });
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      CounterOfferInput(
        proposedMeals: _proposedMeals,
        quotedPrice: double.parse(_priceController.text.trim()),
        estimatedPrepMinutes: int.parse(_prepMinsController.text.trim()),
        kitchenNote: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
              const Text(
                'Send Counter-Offer',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Adjust portions per meal or note a swap so the customer can approve in 1 tap.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              MacroPillStrip(macros: _proposedAvgMacros),
              const SizedBox(height: 12),
              for (int m = 0; m < _proposedMeals.length; m++) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Meal ${m + 1}: ${_proposedMeals[m].name} (${_proposedMeals[m].quantity}×)',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                for (int i = 0; i < _proposedMeals[m].items.length; i++) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _proposedMeals[m].items[i].name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _adjustGrams(m, i, -15),
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 18,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        Text(
                          AppFormatters.grams(
                            _proposedMeals[m].items[i].portionGrams,
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          onPressed: () => _adjustGrams(m, i, 15),
                          icon: const Icon(Icons.add_circle_outline, size: 18),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                const SizedBox(height: 6),
              ],
              const SizedBox(height: 8),
              Builder(
                builder: (_) {
                  final est = OfferPricingService.estimateMeals(_proposedMeals);
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppColors.acceptedBg.withAlpha(130),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Matched to proposed portions (${est.totalBoxes} box${est.totalBoxes == 1 ? '' : 'es'}, ${est.totalGrams.round()}g): '
                      'Est. ${AppFormatters.currency(est.minFairTotal)} – ${AppFormatters.currency(est.maxFairTotal)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accepted,
                      ),
                    ),
                  );
                },
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Offer Price (AED)',
                        prefixText: 'AED ',
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Invalid';
                        }
                        final est =
                            OfferPricingService.estimateMeals(_proposedMeals);
                        if (est.isExcessive(parsed)) {
                          return 'Max ${AppFormatters.currency(est.maxAllowedTotal)}';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _prepMinsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Prep Time',
                        suffixText: 'min',
                      ),
                      validator: (v) {
                        final parsed = int.tryParse((v ?? '').trim());
                        return (parsed == null || parsed <= 0)
                            ? 'Invalid'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Explain Counter-Offer',
                  hintText:
                      'e.g., Adjusted protein to hit exact macro goal / swapped sea bass for salmon.',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Explain what changed for the customer'
                    : null,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                  ),
                  onPressed: _confirm,
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: const Text('Send Counter-Offer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<DeclineDecisionInput?> showDeclineRequestSheet(
  BuildContext context, {
  required MealRequest request,
}) {
  return showModalBottomSheet<DeclineDecisionInput>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _DeclineRequestSheet(request: request),
  );
}

class _DeclineRequestSheet extends StatefulWidget {
  const _DeclineRequestSheet({required this.request});

  final MealRequest request;

  @override
  State<_DeclineRequestSheet> createState() => _DeclineRequestSheetState();
}

class _DeclineRequestSheetState extends State<_DeclineRequestSheet> {
  String _selectedReason = kDeclineReasons.first;
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _confirm() {
    Navigator.of(context).pop(
      DeclineDecisionInput(
        reason: _selectedReason,
        kitchenNote: _noteController.text.trim(),
      ),
    );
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
                    color: AppColors.declinedBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.cancel_rounded,
                    color: AppColors.declined,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Decline Meal Prep Request',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Select a reason so the customer can revise and resubmit',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Decline Reason',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _selectedReason,
              onChanged: (value) {
                if (value != null) setState(() => _selectedReason = value);
              },
              child: Column(
                children: [
                  for (final reason in kDeclineReasons)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(reason, style: const TextStyle(fontSize: 13.5)),
                      value: reason,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Suggestion or Note for Customer (optional)',
                hintText:
                    'e.g., Swap wild salmon for chicken breast or pick the afternoon slot.',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.declined,
                ),
                onPressed: _confirm,
                icon: const Icon(Icons.close_rounded),
                label: const Text('Confirm Decline'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
