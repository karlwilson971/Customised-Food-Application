import 'package:material_ui/material_ui.dart';

import '../../models/food_item.dart';
import '../../models/meal_request.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';

class CustomerAlternativeInput {
  const CustomerAlternativeInput({
    required this.message,
    required this.proposedMeals,
  });

  final String message;
  final List<CustomMeal> proposedMeals;
}

/// Opens a sheet for the Customer to reply to a restaurant's offer/alternative
/// with their own counter-alternative (counts toward the 3-exchange max).
Future<CustomerAlternativeInput?> showCustomerAlternativeSheet(
  BuildContext context, {
  required MealRequest request,
}) {
  return showModalBottomSheet<CustomerAlternativeInput>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _CustomerAlternativeSheet(request: request),
  );
}

class _CustomerAlternativeSheet extends StatefulWidget {
  const _CustomerAlternativeSheet({required this.request});

  final MealRequest request;

  @override
  State<_CustomerAlternativeSheet> createState() =>
      _CustomerAlternativeSheetState();
}

class _CustomerAlternativeSheetState extends State<_CustomerAlternativeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  late List<CustomMeal> _meals;

  @override
  void initState() {
    super.initState();
    _meals = widget.request.meals
        .map((m) => m.copyWith(items: List<FoodItem>.from(m.items)))
        .toList();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _adjustGrams(int mealIndex, int itemIndex, double delta) {
    setState(() {
      final meal = _meals[mealIndex];
      final updated = List<FoodItem>.from(meal.items);
      final item = updated[itemIndex];
      updated[itemIndex] =
          item.withPortionGrams((item.portionGrams + delta).clamp(10, 600));
      _meals[mealIndex] = meal.copyWith(items: updated);
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      CustomerAlternativeInput(
        message: _messageController.text.trim(),
        proposedMeals: _meals,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nextRound = widget.request.negotiationRound + 1;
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
              Text(
                'Reply with Alternative ($nextRound/$kMaxNegotiationExchanges)',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Adjust any portion or suggest an alternative. The restaurant will have 5:00 to respond.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              for (int m = 0; m < _meals.length; m++) ...[
                Text(
                  'Meal ${m + 1}: ${_meals[m].name}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                for (int i = 0; i < _meals[m].items.length; i++) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _meals[m].items[i].name,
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
                          AppFormatters.grams(_meals[m].items[i].portionGrams),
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
              TextFormField(
                controller: _messageController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Message / Counter-Proposal to Restaurant',
                  hintText:
                      'e.g., Keep chicken at 180g and swap sweet potato for basmati rice.',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Explain your alternative for the restaurant'
                    : null,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.reply_rounded, size: 18),
                  label: Text(
                    'Send Alternative ($nextRound/$kMaxNegotiationExchanges)',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
