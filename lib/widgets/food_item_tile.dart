import 'package:material_ui/material_ui.dart';

import '../models/food_item.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'macro_summary_card.dart';

class FoodItemTile extends StatelessWidget {
  const FoodItemTile({
    super.key,
    required this.item,
    this.batchMealCount,
    this.onDecreasePortion,
    this.onIncreasePortion,
    this.onToggleCondimentPlacement,
    this.onRemove,
  });

  final FoodItem item;
  final int? batchMealCount;
  final VoidCallback? onDecreasePortion;
  final VoidCallback? onIncreasePortion;
  final VoidCallback? onToggleCondimentPlacement;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color tint) = switch (item.category) {
      FoodCategory.protein => (Icons.set_meal_rounded, AppColors.protein),
      FoodCategory.carbohydrate => (Icons.rice_bowl_rounded, AppColors.carbs),
      FoodCategory.vegetable => (Icons.eco_rounded, AppColors.accepted),
      FoodCategory.healthyFat => (Icons.water_drop_rounded, AppColors.fat),
      FoodCategory.sauceOrSeasoning => (
          Icons.local_dining_rounded,
          AppColors.secondary,
        ),
      FoodCategory.custom => (Icons.tune_rounded, AppColors.primary),
    };

    final showPlacementBadge = item.isCondiment;
    final effectivePlacement =
        item.condimentPlacement == CondimentPlacement.none
            ? CondimentPlacement.onTheSide
            : item.condimentPlacement;
    final isMixedIn = effectivePlacement == CondimentPlacement.withinMeal;

    return SurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint.withAlpha(26),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: tint),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      batchMealCount != null
                          ? '${AppFormatters.grams(item.portionGrams)} / meal  •  Batch total: ${AppFormatters.batchWeight(item.portionGrams, batchMealCount!)}'
                          : '${AppFormatters.grams(item.portionGrams)}  •  ${item.category.label}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: AppColors.textMuted,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove item',
                ),
            ],
          ),
          if (showPlacementBadge) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isMixedIn
                        ? AppColors.primary.withAlpha(24)
                        : AppColors.secondary.withAlpha(28),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMixedIn
                            ? Icons.blender_outlined
                            : Icons.takeout_dining_outlined,
                        size: 13,
                        color:
                            isMixedIn ? AppColors.primary : AppColors.secondary,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          isMixedIn ? 'Mixed In' : 'On the Side',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isMixedIn
                                ? AppColors.primary
                                : AppColors.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onToggleCondimentPlacement != null)
                  InkWell(
                    onTap: onToggleCondimentPlacement,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Text(
                        isMixedIn ? 'Switch to Side' : 'Switch to Mixed In',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          MacroPillStrip(macros: item.macros),
          if (item.prepNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.notes_rounded,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    item.prepNote,
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (onDecreasePortion != null || onIncreasePortion != null) ...[
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Adjust portion',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    _PortionChipButton(
                      label: item.isCondiment ? '-10g' : '-25g',
                      onTap: onDecreasePortion,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppFormatters.grams(item.portionGrams),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _PortionChipButton(
                      label: item.isCondiment ? '+10g' : '+25g',
                      onTap: onIncreasePortion,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PortionChipButton extends StatelessWidget {
  const _PortionChipButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}
