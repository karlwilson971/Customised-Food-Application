import 'package:flutter/foundation.dart';

import '../models/food_item.dart';
import '../models/meal_request.dart';

/// Weight- and ingredient-based UAE AED price estimate for a custom meal request.
@immutable
class OfferPriceEstimate {
  const OfferPriceEstimate({
    required this.suggestedTotal,
    required this.minFairTotal,
    required this.maxFairTotal,
    required this.maxAllowedTotal,
    required this.totalBoxes,
    required this.totalGrams,
    required this.distinctMealCount,
  });

  /// Realistic UAE kitchen midpoint quote in AED.
  final double suggestedTotal;

  /// Lower bound of fair UAE pricing.
  final double minFairTotal;

  /// Upper bound of fair UAE pricing.
  final double maxFairTotal;

  /// Hard validation cap (prevents mismatched quotes like AED 225 on a 1-box meal).
  final double maxAllowedTotal;

  final int totalBoxes;
  final double totalGrams;
  final int distinctMealCount;

  double get averagePerBox =>
      totalBoxes > 0 ? suggestedTotal / totalBoxes : suggestedTotal;

  bool isWithinFairRange(double quotedPrice) =>
      quotedPrice >= minFairTotal && quotedPrice <= maxFairTotal;

  bool isExcessive(double quotedPrice) => quotedPrice > maxAllowedTotal;
}

/// Computes realistic UAE (AED) kitchen quotes directly from the customer's
/// exact meals, food categories, gram portions, and box quantities.
class OfferPricingService {
  const OfferPricingService._();

  /// Base prep, macro-weighing, and eco container cost per box (AED).
  static const double _basePrepPerBoxAed = 6.00;

  /// Minimum realistic price for a single custom-cooked box in UAE (AED).
  static const double _minSingleBoxAed = 12.00;

  static const List<String> _premiumProteinKeywords = [
    'salmon',
    'steak',
    'sirloin',
    'ribeye',
    'tenderloin',
    'beef',
    'lamb',
    'shrimp',
    'prawn',
    'tuna',
    'sea bass',
    'seabass',
    'cod',
    'halibut',
    'duck',
    'bison',
    'veal',
  ];

  /// Estimates ingredient + cooking cost in AED for one [FoodItem] at its [portionGrams].
  static double estimateItemCostAed(FoodItem item) {
    final grams = item.portionGrams.clamp(0.0, 2000.0);
    final ratePer100g = _ratePer100gAed(item);
    final raw = (grams / 100.0) * ratePer100g;
    if (item.category == FoodCategory.sauceOrSeasoning && grams > 0) {
      return raw < 1.0 ? 1.0 : raw;
    }
    return raw;
  }

  static double _ratePer100gAed(FoodItem item) {
    switch (item.category) {
      case FoodCategory.protein:
        final lower = item.name.toLowerCase();
        final isPremium = _premiumProteinKeywords.any(lower.contains);
        return isPremium ? 14.00 : 9.50;
      case FoodCategory.carbohydrate:
        return 3.00;
      case FoodCategory.vegetable:
        return 3.50;
      case FoodCategory.healthyFat:
        return 7.00;
      case FoodCategory.sauceOrSeasoning:
        return 3.50;
      case FoodCategory.custom:
        return 4.50;
    }
  }

  /// Estimates the AED cost of a single box of [meal].
  static double estimateSingleMealBoxAed(CustomMeal meal) {
    final ingredientsCost = meal.items.fold<double>(
      0.0,
      (sum, item) => sum + estimateItemCostAed(item),
    );
    final rawBox = _basePrepPerBoxAed + ingredientsCost;
    return rawBox < _minSingleBoxAed ? _minSingleBoxAed : rawBox;
  }

  /// Estimates the complete AED quote for a list of [meals].
  static OfferPriceEstimate estimateMeals(List<CustomMeal> meals) {
    final totalBoxes = meals.fold<int>(0, (sum, m) => sum + m.quantity);
    final totalGrams = meals.fold<double>(
      0.0,
      (sum, m) => sum + (m.perBoxWeightGrams * m.quantity),
    );

    if (meals.isEmpty || totalBoxes <= 0) {
      return const OfferPriceEstimate(
        suggestedTotal: _minSingleBoxAed,
        minFairTotal: 10.0,
        maxFairTotal: 18.0,
        maxAllowedTotal: 30.0,
        totalBoxes: 0,
        totalGrams: 0,
        distinctMealCount: 0,
      );
    }

    final rawTotal = meals.fold<double>(
      0.0,
      (sum, meal) => sum + (estimateSingleMealBoxAed(meal) * meal.quantity),
    );
    final suggested = _roundToHalfAed(rawTotal);
    final minFair = _roundToHalfAed((suggested * 0.75).clamp(10.0, suggested));
    final maxFair = _roundToHalfAed(suggested * 1.45);
    final maxAllowed = _roundToHalfAed((suggested * 2.0).clamp(35.0, 10000.0));

    return OfferPriceEstimate(
      suggestedTotal: suggested,
      minFairTotal: minFair,
      maxFairTotal: maxFair,
      maxAllowedTotal: maxAllowed,
      totalBoxes: totalBoxes,
      totalGrams: totalGrams,
      distinctMealCount: meals.length,
    );
  }

  /// Convenience wrapper for an entire [MealRequest].
  static OfferPriceEstimate estimateRequest(MealRequest request) =>
      estimateMeals(request.meals);

  static double _roundToHalfAed(double value) => (value * 2).round() / 2.0;
}
