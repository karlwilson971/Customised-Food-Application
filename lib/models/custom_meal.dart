import 'package:flutter/foundation.dart';

import 'food_item.dart';
import 'macro_nutrients.dart';

/// A distinct meal inside a customer's meal prep request (e.g., "Lunch: Chicken & Rice", 5 boxes).
@immutable
class CustomMeal {
  const CustomMeal({
    required this.id,
    required this.name,
    required this.quantity,
    required this.items,
    this.targetMacros,
  });

  final String id;
  final String name;
  final int quantity;
  final List<FoodItem> items;
  final MacroNutrients? targetMacros;

  /// Macronutrients for one box of this specific meal.
  MacroNutrients get perBoxMacros {
    return items.fold<MacroNutrients>(
      MacroNutrients.zero,
      (sum, item) => sum + item.macros,
    );
  }

  /// Total macronutrients across all [quantity] boxes of this meal.
  MacroNutrients get totalBatchMacros =>
      perBoxMacros.scale(quantity.toDouble());

  /// Net food weight for one box of this meal in grams.
  double get perBoxWeightGrams {
    return items.fold<double>(0.0, (sum, item) => sum + item.portionGrams);
  }

  CustomMeal copyWith({
    String? id,
    String? name,
    int? quantity,
    List<FoodItem>? items,
    MacroNutrients? targetMacros,
    bool clearTargetMacros = false,
  }) {
    return CustomMeal(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      items: items ?? this.items,
      targetMacros:
          clearTargetMacros ? null : (targetMacros ?? this.targetMacros),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'quantity': quantity,
        'items': items.map((e) => e.toJson()).toList(),
        'targetMacros': targetMacros?.toJson(),
      };

  factory CustomMeal.fromJson(Map<String, dynamic> json) {
    final rawTarget = json['targetMacros'] as Map<String, dynamic>?;
    return CustomMeal(
      id: json['id'] as String,
      name: json['name'] as String,
      quantity: (json['quantity'] as int?) ?? 1,
      items: (json['items'] as List<dynamic>)
          .map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      targetMacros:
          rawTarget != null ? MacroNutrients.fromJson(rawTarget) : null,
    );
  }
}
