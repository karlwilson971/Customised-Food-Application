import 'package:flutter_test/flutter_test.dart';
import 'package:macro_prep/data/food_catalog.dart';
import 'package:macro_prep/models/custom_meal.dart';
import 'package:macro_prep/models/food_item.dart';
import 'package:macro_prep/models/macro_nutrients.dart';
import 'package:macro_prep/services/ingredient_master_service.dart';
import 'package:macro_prep/services/macro_solver.dart';
import 'package:macro_prep/services/offer_pricing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MacroNutrients, MacroPortionSolver & IngredientMasterService', () {
    test('calculates calories using 4/4/9 Atwater formula', () {
      const macros = MacroNutrients(
        proteinGrams: 50,
        carbsGrams: 40,
        fatGrams: 10,
      );
      expect(macros.calories, closeTo(450.0, 0.01));
      expect(macros.proteinPercent, closeTo(200 / 450, 0.001));
      expect(macros.carbsPercent, closeTo(160 / 450, 0.001));
      expect(macros.fatPercent, closeTo(90 / 450, 0.001));
    });

    test('adds and scales macros accurately', () {
      const a = MacroNutrients(proteinGrams: 30, carbsGrams: 20, fatGrams: 5);
      const b = MacroNutrients(proteinGrams: 10, carbsGrams: 40, fatGrams: 15);
      final sum = a + b;
      expect(sum.proteinGrams, 40);
      expect(sum.carbsGrams, 60);
      expect(sum.fatGrams, 20);

      final doubled = a.scale(2);
      expect(doubled.proteinGrams, 60);
      expect(doubled.carbsGrams, 40);
      expect(doubled.fatGrams, 10);
    });

    test('FoodItem.withPortionGrams scales macros proportionally', () {
      const chicken = FoodItem(
        id: 'f1',
        name: 'Chicken Breast',
        portionGrams: 100,
        category: FoodCategory.protein,
        macros: MacroNutrients(proteinGrams: 30, carbsGrams: 0, fatGrams: 4),
      );

      final larger = chicken.withPortionGrams(150);
      expect(larger.portionGrams, 150);
      expect(larger.macros.proteinGrams, closeTo(45, 0.01));
      expect(larger.macros.fatGrams, closeTo(6, 0.01));
    });

    test('MacroPortionSolver balances portions closely to target macros', () {
      final chicken = kFoodCatalog
          .firstWhere((t) => t.id == 'tpl_chicken_breast')
          .toFoodItem(itemId: '1', portionGrams: 100);
      final rice = kFoodCatalog
          .firstWhere((t) => t.id == 'tpl_jasmine_rice')
          .toFoodItem(itemId: '2', portionGrams: 100);
      final avocado = kFoodCatalog
          .firstWhere((t) => t.id == 'tpl_avocado')
          .toFoodItem(itemId: '3', portionGrams: 20);

      const target = MacroNutrients(
        proteinGrams: 60,
        carbsGrams: 55,
        fatGrams: 16,
      );

      final solved = MacroPortionSolver.solve(
        items: [chicken, rice, avocado],
        target: target,
      );

      expect(solved.optimizedItems.length, 3);
      for (final item in solved.optimizedItems) {
        expect(item.portionGrams % 5, 0);
      }
      expect(solved.proteinError, lessThan(4.0));
      expect(solved.carbsError, lessThan(4.0));
      expect(solved.fatError, lessThan(3.0));
    });

    test(
      'IngredientMasterService loads 8,000+ deduplicated USDA foods and supports condiment search',
      () async {
        final service = IngredientMasterService();
        await service.load();
        expect(service.isLoadedFromAsset, isTrue);
        expect(service.totalCount, greaterThan(8000));

        // Verify zero duplicate normalized names across the entire master file
        final normalizedNames = service.items
            .map(
              (e) => e.name
                  .toLowerCase()
                  .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
                  .trim(),
            )
            .toSet();
        expect(normalizedNames.length, service.totalCount);

        final chickenMatches = service.search('Grilled Chicken');
        expect(chickenMatches, isNotEmpty);
        expect(chickenMatches.first.name, 'Grilled Chicken Breast');
        expect(chickenMatches.first.macrosPer100g.proteinGrams, closeTo(31.0, 0.1));

        final condiments = service.search(
          'sriracha',
          category: FoodCategory.sauceOrSeasoning,
        );
        expect(condiments, isNotEmpty);
        final asMixedIn = condiments.first.toFoodItem(
          itemId: 'c1',
          condimentPlacement: CondimentPlacement.withinMeal,
        );
        expect(asMixedIn.condimentPlacement, CondimentPlacement.withinMeal);
      },
    );

    test(
      'OfferPricingService prices 50g chicken + rice + veg in 1 box realistically in AED and flags AED 225 as excessive',
      () {
        const oneBoxMeal = CustomMeal(
          id: 'm_small',
          name: 'Light Lunch Box',
          quantity: 1,
          items: [
            FoodItem(
              id: 'i1',
              name: 'Grilled Chicken Breast',
              portionGrams: 50,
              category: FoodCategory.protein,
              macros: MacroNutrients(
                proteinGrams: 15.5,
                carbsGrams: 0,
                fatGrams: 1.8,
              ),
            ),
            FoodItem(
              id: 'i2',
              name: 'Steamed Jasmine Rice',
              portionGrams: 100,
              category: FoodCategory.carbohydrate,
              macros: MacroNutrients(
                proteinGrams: 2.7,
                carbsGrams: 28.2,
                fatGrams: 0.3,
              ),
            ),
            FoodItem(
              id: 'i3',
              name: 'Steamed Broccoli',
              portionGrams: 80,
              category: FoodCategory.vegetable,
              macros: MacroNutrients(
                proteinGrams: 2.2,
                carbsGrams: 5.6,
                fatGrams: 0.3,
              ),
            ),
          ],
        );

        final estimate = OfferPricingService.estimateMeals(const [oneBoxMeal]);
        expect(estimate.totalBoxes, 1);
        expect(estimate.suggestedTotal, inInclusiveRange(15.0, 22.0));
        expect(estimate.maxFairTotal, lessThan(30.0));
        expect(estimate.isExcessive(225.0), isTrue);
        expect(estimate.isWithinFairRange(estimate.suggestedTotal), isTrue);
      },
    );
  });
}
