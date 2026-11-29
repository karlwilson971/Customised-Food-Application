import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/macro_nutrients.dart';
import '../theme/app_theme.dart';

/// Displays per-meal macronutrients with a custom donut chart and optional target comparison.
class MacroSummaryCard extends StatelessWidget {
  const MacroSummaryCard({
    super.key,
    required this.macros,
    this.targetMacros,
    this.title = 'Per-Meal Macros',
    this.subtitle,
  });

  final MacroNutrients macros;
  final MacroNutrients? targetMacros;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (targetMacros != null) _buildTargetFitChip(),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(
                  painter: _MacroRingPainter(macros: macros),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${macros.calories.round()}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Text(
                          'kcal',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _MacroProgressRow(
                      label: 'Protein',
                      grams: macros.proteinGrams,
                      targetGrams: targetMacros?.proteinGrams,
                      percent: macros.proteinPercent,
                      color: AppColors.protein,
                    ),
                    const SizedBox(height: 10),
                    _MacroProgressRow(
                      label: 'Carbs',
                      grams: macros.carbsGrams,
                      targetGrams: targetMacros?.carbsGrams,
                      percent: macros.carbsPercent,
                      color: AppColors.carbs,
                    ),
                    const SizedBox(height: 10),
                    _MacroProgressRow(
                      label: 'Fat',
                      grams: macros.fatGrams,
                      targetGrams: targetMacros?.fatGrams,
                      percent: macros.fatPercent,
                      color: AppColors.fat,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTargetFitChip() {
    final target = targetMacros!;
    final delta = (macros.calories - target.calories).round();
    final isClose = target.calories > 0 &&
        (delta.abs() / target.calories) <= 0.10;
    final Color fg = isClose ? AppColors.accepted : AppColors.pending;
    final Color bg = isClose ? AppColors.acceptedBg : AppColors.pendingBg;
    final label = delta == 0
        ? 'On target'
        : '${delta > 0 ? '+' : ''}$delta kcal vs goal';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  const _MacroProgressRow({
    required this.label,
    required this.grams,
    required this.targetGrams,
    required this.percent,
    required this.color,
  });

  final String label;
  final double grams;
  final double? targetGrams;
  final double percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double barValue = targetGrams != null && targetGrams! > 0
        ? (grams / targetGrams!).clamp(0.0, 1.0)
        : percent;

    final String rightLabel = targetGrams != null && targetGrams! > 0
        ? '${grams.round()}g / ${targetGrams!.round()}g'
        : '${grams.round()}g (${(percent * 100).round()}%)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            Text(
              rightLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: barValue,
            minHeight: 6,
            backgroundColor: color.withAlpha(32),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _MacroRingPainter extends CustomPainter {
  const _MacroRingPainter({required this.macros});

  final MacroNutrients macros;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 9.0;
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = AppColors.border;

    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);

    if (macros.calories <= 0) return;

    final segments = [
      (macros.proteinPercent, AppColors.protein),
      (macros.carbsPercent, AppColors.carbs),
      (macros.fatPercent, AppColors.fat),
    ];

    double startAngle = -math.pi / 2;
    for (final (fraction, color) in segments) {
      if (fraction <= 0) continue;
      final sweep = fraction * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..color = color;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroRingPainter oldDelegate) {
    return oldDelegate.macros != macros;
  }
}

/// Compact inline pill showing P / C / F / kcal for list cards.
class MacroPillStrip extends StatelessWidget {
  const MacroPillStrip({super.key, required this.macros});

  final MacroNutrients macros;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _pill('${macros.calories.round()} kcal', AppColors.calories),
        _pill('P ${macros.proteinGrams.round()}g', AppColors.protein),
        _pill('C ${macros.carbsGrams.round()}g', AppColors.carbs),
        _pill('F ${macros.fatGrams.round()}g', AppColors.fat),
      ],
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
