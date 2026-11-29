import 'package:material_ui/material_ui.dart';

import '../models/custom_meal.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'food_item_tile.dart';
import 'macro_summary_card.dart';

/// Displays one distinct [CustomMeal] with its box quantity, per-box macros,
/// and itemized food list (showing per-meal and batch weights).
class MealGroupCard extends StatelessWidget {
  const MealGroupCard({
    super.key,
    required this.meal,
    required this.mealNumber,
  });

  final CustomMeal meal;
  final int mealNumber;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      borderColor: AppColors.primary.withAlpha(70),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(24),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'MEAL $mealNumber',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${meal.quantity} box${meal.quantity == 1 ? '' : 'es'} • ${AppFormatters.grams(meal.perBoxWeightGrams)} each',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            meal.name,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          MacroPillStrip(macros: meal.perBoxMacros),
          const SizedBox(height: 12),
          for (int i = 0; i < meal.items.length; i++) ...[
            FoodItemTile(
              item: meal.items[i],
              batchMealCount: meal.quantity,
            ),
            if (i < meal.items.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
