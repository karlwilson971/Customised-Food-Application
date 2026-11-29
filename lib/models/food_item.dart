import 'package:flutter/foundation.dart';

import 'macro_nutrients.dart';

enum FoodCategory {
  protein('Protein'),
  carbohydrate('Carbs'),
  vegetable('Veggies'),
  healthyFat('Healthy Fats'),
  sauceOrSeasoning('Condiment & Sauce'),
  custom('Custom');

  const FoodCategory(this.label);

  final String label;
}

/// Specifies how a condiment or sauce should be packed with the meal.
enum CondimentPlacement {
  none('Standard'),
  withinMeal('Mixed In'),
  onTheSide('On the Side');

  const CondimentPlacement(this.label);

  final String label;
}

/// An individual food item inside a customer's custom meal request.
@immutable
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.portionGrams,
    required this.category,
    required this.macros,
    this.prepNote = '',
    this.templateId,
    this.barcode,
    this.condimentPlacement = CondimentPlacement.none,
  });

  final String id;
  final String name;
  final double portionGrams;
  final FoodCategory category;
  final MacroNutrients macros;
  final String prepNote;
  final String? templateId;
  final String? barcode;
  final CondimentPlacement condimentPlacement;

  bool get isCondiment =>
      category == FoodCategory.sauceOrSeasoning ||
      condimentPlacement != CondimentPlacement.none;

  /// Macros normalized per 100g, useful for portion optimization.
  MacroNutrients get macrosPer100g {
    if (portionGrams <= 0) return MacroNutrients.zero;
    return macros.scale(100.0 / portionGrams);
  }

  /// Scales this food item's portion and macros proportionally to [newGrams].
  FoodItem withPortionGrams(double newGrams) {
    final safeGrams = newGrams.clamp(5.0, 2000.0);
    if (portionGrams <= 0) {
      return copyWith(portionGrams: safeGrams);
    }
    final ratio = safeGrams / portionGrams;
    return copyWith(
      portionGrams: safeGrams,
      macros: macros.scale(ratio),
    );
  }

  FoodItem copyWith({
    String? id,
    String? name,
    double? portionGrams,
    FoodCategory? category,
    MacroNutrients? macros,
    String? prepNote,
    String? templateId,
    String? barcode,
    CondimentPlacement? condimentPlacement,
  }) {
    return FoodItem(
      id: id ?? this.id,
      name: name ?? this.name,
      portionGrams: portionGrams ?? this.portionGrams,
      category: category ?? this.category,
      macros: macros ?? this.macros,
      prepNote: prepNote ?? this.prepNote,
      templateId: templateId ?? this.templateId,
      barcode: barcode ?? this.barcode,
      condimentPlacement: condimentPlacement ?? this.condimentPlacement,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'portionGrams': portionGrams,
        'category': category.name,
        'macros': macros.toJson(),
        'prepNote': prepNote,
        'templateId': templateId,
        'barcode': barcode,
        'condimentPlacement': condimentPlacement.name,
      };

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    final category = FoodCategory.values.firstWhere(
      (c) => c.name == json['category'],
      orElse: () => FoodCategory.custom,
    );
    final rawPlacement = json['condimentPlacement'] as String?;
    final placement = rawPlacement != null
        ? CondimentPlacement.values.firstWhere(
            (p) => p.name == rawPlacement,
            orElse: () => CondimentPlacement.none,
          )
        : (category == FoodCategory.sauceOrSeasoning
            ? CondimentPlacement.onTheSide
            : CondimentPlacement.none);

    return FoodItem(
      id: json['id'] as String,
      name: json['name'] as String,
      portionGrams: (json['portionGrams'] as num).toDouble(),
      category: category,
      macros: MacroNutrients.fromJson(json['macros'] as Map<String, dynamic>),
      prepNote: (json['prepNote'] as String?) ?? '',
      templateId: json['templateId'] as String?,
      barcode: json['barcode'] as String?,
      condimentPlacement: placement,
    );
  }
}

/// A catalog or external nutrition ingredient template with macros defined per 100g.
@immutable
class FoodTemplate {
  const FoodTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.defaultPortionGrams,
    required this.macrosPer100g,
    this.suggestedPrep = '',
    this.aliases = const [],
    this.brand,
    this.barcode,
    this.sourceLabel = 'Ingredient Master',
  });

  final String id;
  final String name;
  final FoodCategory category;
  final double defaultPortionGrams;
  final MacroNutrients macrosPer100g;
  final String suggestedPrep;
  final List<String> aliases;
  final String? brand;
  final String? barcode;
  final String sourceLabel;

  bool get isCondiment => category == FoodCategory.sauceOrSeasoning;

  MacroNutrients macrosForGrams(double grams) {
    return macrosPer100g.scale(grams / 100.0);
  }

  FoodItem toFoodItem({
    required String itemId,
    double? portionGrams,
    String? prepNote,
    CondimentPlacement? condimentPlacement,
  }) {
    final grams = portionGrams ?? defaultPortionGrams;
    final resolvedPlacement = condimentPlacement ??
        (isCondiment ? CondimentPlacement.onTheSide : CondimentPlacement.none);
    return FoodItem(
      id: itemId,
      name: name,
      portionGrams: grams,
      category: category,
      macros: macrosForGrams(grams),
      prepNote: prepNote ?? suggestedPrep,
      templateId: id,
      barcode: barcode,
      condimentPlacement: resolvedPlacement,
    );
  }

  factory FoodTemplate.fromJson(Map<String, dynamic> json) {
    final rawAliases = (json['aliases'] as List<dynamic>?) ?? const [];
    return FoodTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      category: FoodCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => FoodCategory.custom,
      ),
      defaultPortionGrams: (json['defaultPortionGrams'] as num).toDouble(),
      macrosPer100g: MacroNutrients.fromJson(
        json['macrosPer100g'] as Map<String, dynamic>,
      ),
      suggestedPrep: (json['suggestedPrep'] as String?) ?? '',
      aliases: rawAliases.map((e) => e.toString()).toList(growable: false),
      brand: json['brand'] as String?,
      barcode: json['barcode'] as String?,
      sourceLabel: (json['sourceLabel'] as String?) ?? 'Ingredient Master',
    );
  }
}
