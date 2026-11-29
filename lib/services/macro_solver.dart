import '../models/food_item.dart';
import '../models/macro_nutrients.dart';

class MacroSolveResult {
  const MacroSolveResult({
    required this.optimizedItems,
    required this.achievedMacros,
    required this.targetMacros,
  });

  final List<FoodItem> optimizedItems;
  final MacroNutrients achievedMacros;
  final MacroNutrients targetMacros;

  double get calorieError => (achievedMacros.calories - targetMacros.calories).abs();
  double get proteinError =>
      (achievedMacros.proteinGrams - targetMacros.proteinGrams).abs();
  double get carbsError =>
      (achievedMacros.carbsGrams - targetMacros.carbsGrams).abs();
  double get fatError =>
      (achievedMacros.fatGrams - targetMacros.fatGrams).abs();
}

/// Automatically solves gram portions for a customer's selected food list to hit [target].
///
/// Uses bounded projected coordinate descent on energy-weighted macro error,
/// keeping portions realistic per [FoodCategory] and rounding to 5g increments.
class MacroPortionSolver {
  static (double minGrams, double maxGrams) _boundsFor(FoodItem item) {
    return switch (item.category) {
      FoodCategory.protein => (60.0, 360.0),
      FoodCategory.carbohydrate => (40.0, 360.0),
      FoodCategory.vegetable => (60.0, 240.0),
      FoodCategory.healthyFat => (10.0, 120.0),
      FoodCategory.sauceOrSeasoning => (15.0, 75.0),
      FoodCategory.custom => (25.0, 360.0),
    };
  }

  static MacroSolveResult solve({
    required List<FoodItem> items,
    required MacroNutrients target,
  }) {
    if (items.isEmpty) {
      return MacroSolveResult(
        optimizedItems: const [],
        achievedMacros: MacroNutrients.zero,
        targetMacros: target,
      );
    }

    // Per-gram macro vectors for each item
    final perGram = items.map((item) {
      final m = item.macrosPer100g;
      return (m.proteinGrams / 100.0, m.carbsGrams / 100.0, m.fatGrams / 100.0);
    }).toList(growable: false);

    final bounds = items.map(_boundsFor).toList(growable: false);
    final weights = items
        .asMap()
        .entries
        .map((e) => e.value.portionGrams.clamp(bounds[e.key].$1, bounds[e.key].$2))
        .toList();

    // Energy-balanced weights (1g fat = 2.25x kcal of 1g protein/carbs)
    const double wP = 1.0;
    const double wC = 1.0;
    const double wF = 2.25;

    double currentP = 0;
    double currentC = 0;
    double currentF = 0;
    for (int i = 0; i < items.length; i++) {
      currentP += weights[i] * perGram[i].$1;
      currentC += weights[i] * perGram[i].$2;
      currentF += weights[i] * perGram[i].$3;
    }

    // Coordinate descent iterations
    for (int iter = 0; iter < 60; iter++) {
      for (int i = 0; i < items.length; i++) {
        final (p, c, f) = perGram[i];
        final denom = (wP * p * p) + (wC * c * c) + (wF * f * f);
        if (denom <= 1e-9) continue;

        final remP = target.proteinGrams - (currentP - weights[i] * p);
        final remC = target.carbsGrams - (currentC - weights[i] * c);
        final remF = target.fatGrams - (currentF - weights[i] * f);

        final optimal = ((wP * p * remP) + (wC * c * remC) + (wF * f * remF)) / denom;
        final clamped = optimal.clamp(bounds[i].$1, bounds[i].$2);

        final delta = clamped - weights[i];
        weights[i] = clamped;
        currentP += delta * p;
        currentC += delta * c;
        currentF += delta * f;
      }
    }

    // Round portions to clean 5g culinary steps within bounds
    final optimized = <FoodItem>[];
    MacroNutrients achieved = MacroNutrients.zero;
    for (int i = 0; i < items.length; i++) {
      final rounded = ((weights[i] / 5.0).round() * 5.0)
          .clamp(bounds[i].$1, bounds[i].$2);
      final updated = items[i].withPortionGrams(rounded);
      optimized.add(updated);
      achieved = achieved + updated.macros;
    }

    return MacroSolveResult(
      optimizedItems: optimized,
      achievedMacros: achieved,
      targetMacros: target,
    );
  }
}
