import 'package:material_ui/material_ui.dart';

import '../models/meal_request.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Displays the live 5-step kitchen fulfillment tracker for confirmed orders.
class FulfillmentTrackerCard extends StatelessWidget {
  const FulfillmentTrackerCard({super.key, required this.request});

  final MealRequest request;

  static const List<MealRequestStatus> _stages = [
    MealRequestStatus.accepted,
    MealRequestStatus.prepping,
    MealRequestStatus.packed,
    MealRequestStatus.outForDelivery,
    MealRequestStatus.delivered,
  ];

  int get _currentStageIndex => _stages.indexOf(request.status);

  @override
  Widget build(BuildContext context) {
    final currentIdx = _currentStageIndex;
    if (currentIdx == -1) return const SizedBox.shrink();

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Live Fulfillment Progress',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${currentIdx + 1} / ${_stages.length}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < _stages.length; i++) ...[
            _StageRow(
              stage: _stages[i],
              isCompleted: i < currentIdx,
              isCurrent: i == currentIdx,
              isLast: i == _stages.length - 1,
            ),
          ],
        ],
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.stage,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLast,
  });

  final MealRequestStatus stage;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final Color dotColor = isCompleted || isCurrent
        ? AppColors.primary
        : AppColors.border;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.primary
                    : (isCurrent
                        ? AppColors.primary.withAlpha(32)
                        : AppColors.canvas),
                shape: BoxShape.circle,
                border: Border.all(color: dotColor, width: 2),
              ),
              child: isCompleted
                  ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
                  : (isCurrent
                      ? Center(
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 22,
                color: isCompleted ? AppColors.primary : AppColors.border,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              stage.label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isCurrent || isCompleted
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: isCurrent
                    ? AppColors.primary
                    : (isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textMuted),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Printable-style container lid nutrition label displayed once a batch is Weighed & Packed.
class MacroBoxLabelCard extends StatelessWidget {
  const MacroBoxLabelCard({super.key, required this.request});

  final MealRequest request;

  @override
  Widget build(BuildContext context) {
    final macros = request.perMealMacros;
    final kitchenName =
        request.acceptedOffer?.kitchenName ?? 'Partner Cloud Kitchen';
    final code = 'BOX-${request.id.toUpperCase()}-${request.mealCount}X';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.textPrimary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.qr_code_2_rounded, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MACROPREP BOX LABEL',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      '$kitchenName • $code',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: AppColors.textPrimary, thickness: 2),
          const SizedBox(height: 8),
          Text(
            request.title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Net Weight: ${AppFormatters.grams(request.perMealWeightGrams)} / box  •  Batch of ${request.mealCount}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _LabelMetric('KCAL', '${macros.calories.round()}'),
                _LabelMetric('PROTEIN', '${macros.proteinGrams.round()}g'),
                _LabelMetric('CARBS', '${macros.carbsGrams.round()}g'),
                _LabelMetric('FAT', '${macros.fatGrams.round()}g'),
              ],
            ),
          ),
          if (request.hasAllergies) ...[
            const SizedBox(height: 8),
            Text(
              'ALLERGEN NOTE: ${request.allergies.toUpperCase()}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppColors.declined,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LabelMetric extends StatelessWidget {
  const _LabelMetric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
