import 'package:flutter/foundation.dart';

/// Represents macronutrients in grams along with calculated energy in kcal.
@immutable
class MacroNutrients {
  const MacroNutrients({
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  static const MacroNutrients zero = MacroNutrients(
    proteinGrams: 0,
    carbsGrams: 0,
    fatGrams: 0,
  );

  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;

  /// Standard Atwater energy calculation: 4 kcal/g protein, 4 kcal/g carbs, 9 kcal/g fat.
  double get calories =>
      (proteinGrams * 4.0) + (carbsGrams * 4.0) + (fatGrams * 9.0);

  double get proteinCalories => proteinGrams * 4.0;
  double get carbsCalories => carbsGrams * 4.0;
  double get fatCalories => fatGrams * 9.0;

  double get proteinPercent =>
      calories <= 0 ? 0 : (proteinCalories / calories).clamp(0.0, 1.0);
  double get carbsPercent =>
      calories <= 0 ? 0 : (carbsCalories / calories).clamp(0.0, 1.0);
  double get fatPercent =>
      calories <= 0 ? 0 : (fatCalories / calories).clamp(0.0, 1.0);

  MacroNutrients operator +(MacroNutrients other) {
    return MacroNutrients(
      proteinGrams: proteinGrams + other.proteinGrams,
      carbsGrams: carbsGrams + other.carbsGrams,
      fatGrams: fatGrams + other.fatGrams,
    );
  }

  MacroNutrients operator -(MacroNutrients other) {
    return MacroNutrients(
      proteinGrams: proteinGrams - other.proteinGrams,
      carbsGrams: carbsGrams - other.carbsGrams,
      fatGrams: fatGrams - other.fatGrams,
    );
  }

  MacroNutrients scale(double factor) {
    return MacroNutrients(
      proteinGrams: proteinGrams * factor,
      carbsGrams: carbsGrams * factor,
      fatGrams: fatGrams * factor,
    );
  }

  MacroNutrients copyWith({
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
  }) {
    return MacroNutrients(
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
    );
  }

  Map<String, dynamic> toJson() => {
        'proteinGrams': proteinGrams,
        'carbsGrams': carbsGrams,
        'fatGrams': fatGrams,
      };

  factory MacroNutrients.fromJson(Map<String, dynamic> json) {
    return MacroNutrients(
      proteinGrams: (json['proteinGrams'] as num).toDouble(),
      carbsGrams: (json['carbsGrams'] as num).toDouble(),
      fatGrams: (json['fatGrams'] as num).toDouble(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MacroNutrients &&
        other.proteinGrams == proteinGrams &&
        other.carbsGrams == carbsGrams &&
        other.fatGrams == fatGrams;
  }

  @override
  int get hashCode => Object.hash(proteinGrams, carbsGrams, fatGrams);

  @override
  String toString() =>
      'MacroNutrients(P: ${proteinGrams.toStringAsFixed(1)}g, '
      'C: ${carbsGrams.toStringAsFixed(1)}g, '
      'F: ${fatGrams.toStringAsFixed(1)}g, '
      '${calories.round()} kcal)';
}
