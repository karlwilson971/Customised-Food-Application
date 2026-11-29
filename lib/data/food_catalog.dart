import '../models/cloud_kitchen.dart';
import '../models/food_item.dart';
import '../models/macro_nutrients.dart';
import '../models/meal_request.dart';

/// Curated catalog of common meal-prep ingredients with macros per 100g cooked/ready weight.
const List<FoodTemplate> kFoodCatalog = [
  // Proteins
  FoodTemplate(
    id: 'tpl_chicken_breast',
    name: 'Grilled Chicken Breast',
    category: FoodCategory.protein,
    defaultPortionGrams: 180,
    macrosPer100g:
        MacroNutrients(proteinGrams: 31.0, carbsGrams: 0.0, fatGrams: 3.6),
    suggestedPrep: 'Herb-marinated, flame grilled',
  ),
  FoodTemplate(
    id: 'tpl_atlantic_salmon',
    name: 'Baked Atlantic Salmon',
    category: FoodCategory.protein,
    defaultPortionGrams: 160,
    macrosPer100g:
        MacroNutrients(proteinGrams: 22.1, carbsGrams: 0.0, fatGrams: 12.4),
    suggestedPrep: 'Lemon pepper crust, skinless',
  ),
  FoodTemplate(
    id: 'tpl_lean_beef',
    name: 'Lean Beef Sirloin',
    category: FoodCategory.protein,
    defaultPortionGrams: 160,
    macrosPer100g:
        MacroNutrients(proteinGrams: 27.0, carbsGrams: 0.0, fatGrams: 7.5),
    suggestedPrep: 'Medium-well, sliced thin',
  ),
  FoodTemplate(
    id: 'tpl_turkey_mince',
    name: '93% Lean Ground Turkey',
    category: FoodCategory.protein,
    defaultPortionGrams: 170,
    macrosPer100g:
        MacroNutrients(proteinGrams: 25.0, carbsGrams: 0.0, fatGrams: 8.0),
    suggestedPrep: 'Garlic & smoked paprika pan-sear',
  ),
  FoodTemplate(
    id: 'tpl_crispy_tofu',
    name: 'Roasted Firm Tofu',
    category: FoodCategory.protein,
    defaultPortionGrams: 180,
    macrosPer100g:
        MacroNutrients(proteinGrams: 15.8, carbsGrams: 2.4, fatGrams: 8.7),
    suggestedPrep: 'Pressed and air-roasted with tamari',
  ),
  FoodTemplate(
    id: 'tpl_egg_whites',
    name: 'Scrambled Egg Whites',
    category: FoodCategory.protein,
    defaultPortionGrams: 200,
    macrosPer100g:
        MacroNutrients(proteinGrams: 10.9, carbsGrams: 0.7, fatGrams: 0.2),
    suggestedPrep: 'Light olive oil spray, chives',
  ),
  FoodTemplate(
    id: 'tpl_shrimp',
    name: 'Garlic Grilled Shrimp',
    category: FoodCategory.protein,
    defaultPortionGrams: 150,
    macrosPer100g:
        MacroNutrients(proteinGrams: 24.0, carbsGrams: 0.2, fatGrams: 0.3),
    suggestedPrep: 'Peeled, lemon garlic sear',
  ),

  // Carbohydrates
  FoodTemplate(
    id: 'tpl_jasmine_rice',
    name: 'Steamed Jasmine Rice',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 180,
    macrosPer100g:
        MacroNutrients(proteinGrams: 2.7, carbsGrams: 28.2, fatGrams: 0.3),
    suggestedPrep: 'Steamed plain, no butter',
  ),
  FoodTemplate(
    id: 'tpl_sweet_potato',
    name: 'Roasted Sweet Potato Cubes',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 180,
    macrosPer100g:
        MacroNutrients(proteinGrams: 2.0, carbsGrams: 20.7, fatGrams: 0.2),
    suggestedPrep: 'Oven-roasted with rosemary',
  ),
  FoodTemplate(
    id: 'tpl_quinoa',
    name: 'Tri-Color Quinoa',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 160,
    macrosPer100g:
        MacroNutrients(proteinGrams: 4.4, carbsGrams: 21.3, fatGrams: 1.9),
    suggestedPrep: 'Simmered in vegetable broth',
  ),
  FoodTemplate(
    id: 'tpl_whole_wheat_pasta',
    name: 'Whole-Wheat Penne',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 160,
    macrosPer100g:
        MacroNutrients(proteinGrams: 5.3, carbsGrams: 26.5, fatGrams: 0.5),
    suggestedPrep: 'Al dente',
  ),
  FoodTemplate(
    id: 'tpl_rolled_oats',
    name: 'Protein Overnight Oats',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 150,
    macrosPer100g:
        MacroNutrients(proteinGrams: 5.5, carbsGrams: 18.0, fatGrams: 2.5),
    suggestedPrep: 'Almond milk base, cinnamon',
  ),

  // Vegetables
  FoodTemplate(
    id: 'tpl_broccoli',
    name: 'Steamed Broccoli Florets',
    category: FoodCategory.vegetable,
    defaultPortionGrams: 120,
    macrosPer100g:
        MacroNutrients(proteinGrams: 2.4, carbsGrams: 7.2, fatGrams: 0.4),
    suggestedPrep: 'Crisp-tender, pinch of sea salt',
  ),
  FoodTemplate(
    id: 'tpl_asparagus',
    name: 'Charred Asparagus Spears',
    category: FoodCategory.vegetable,
    defaultPortionGrams: 110,
    macrosPer100g:
        MacroNutrients(proteinGrams: 2.4, carbsGrams: 4.1, fatGrams: 0.2),
    suggestedPrep: 'Grilled with cracked black pepper',
  ),
  FoodTemplate(
    id: 'tpl_spinach',
    name: 'Sauteed Baby Spinach',
    category: FoodCategory.vegetable,
    defaultPortionGrams: 100,
    macrosPer100g:
        MacroNutrients(proteinGrams: 2.9, carbsGrams: 3.6, fatGrams: 0.4),
    suggestedPrep: 'Light garlic saute',
  ),
  FoodTemplate(
    id: 'tpl_mixed_peppers',
    name: 'Roasted Bell Peppers & Zucchini',
    category: FoodCategory.vegetable,
    defaultPortionGrams: 120,
    macrosPer100g:
        MacroNutrients(proteinGrams: 1.2, carbsGrams: 5.4, fatGrams: 0.3),
    suggestedPrep: 'Char-roasted medallions',
  ),

  // Healthy Fats
  FoodTemplate(
    id: 'tpl_avocado',
    name: 'Fresh Sliced Avocado',
    category: FoodCategory.healthyFat,
    defaultPortionGrams: 60,
    macrosPer100g:
        MacroNutrients(proteinGrams: 2.0, carbsGrams: 8.5, fatGrams: 14.7),
    suggestedPrep: 'Packed separately with lime wedge',
  ),
  FoodTemplate(
    id: 'tpl_olive_oil',
    name: 'Extra Virgin Olive Oil Drizzle',
    category: FoodCategory.healthyFat,
    defaultPortionGrams: 15,
    macrosPer100g:
        MacroNutrients(proteinGrams: 0.0, carbsGrams: 0.0, fatGrams: 100.0),
    suggestedPrep: 'Measured in side cup',
  ),
  FoodTemplate(
    id: 'tpl_almonds',
    name: 'Toasted Sliced Almonds',
    category: FoodCategory.healthyFat,
    defaultPortionGrams: 25,
    macrosPer100g:
        MacroNutrients(proteinGrams: 21.2, carbsGrams: 21.6, fatGrams: 49.9),
    suggestedPrep: 'Side topping packet',
  ),

  // Sauces & Seasonings
  FoodTemplate(
    id: 'tpl_tzatziki',
    name: 'Greek Yogurt Tzatziki',
    category: FoodCategory.sauceOrSeasoning,
    defaultPortionGrams: 45,
    macrosPer100g:
        MacroNutrients(proteinGrams: 6.0, carbsGrams: 5.5, fatGrams: 2.0),
    suggestedPrep: '2oz sauce cup on the side',
  ),
  FoodTemplate(
    id: 'tpl_teriyaki',
    name: 'Low-Sugar Teriyaki Glaze',
    category: FoodCategory.sauceOrSeasoning,
    defaultPortionGrams: 30,
    macrosPer100g:
        MacroNutrients(proteinGrams: 3.0, carbsGrams: 16.0, fatGrams: 0.2),
    suggestedPrep: 'Sauce on the side',
  ),
];

/// Quick-start macro target presets for customers.
class MacroGoalPreset {
  const MacroGoalPreset({
    required this.name,
    required this.subtitle,
    required this.targetMacros,
    required this.recommendedTitle,
  });

  final String name;
  final String subtitle;
  final MacroNutrients targetMacros;
  final String recommendedTitle;
}

const List<MacroGoalPreset> kMacroGoalPresets = [
  MacroGoalPreset(
    name: 'Lean Cut',
    subtitle: 'High protein, moderate carbs, low fat (~465 kcal/meal)',
    targetMacros: MacroNutrients(proteinGrams: 50, carbsGrams: 40, fatGrams: 12),
    recommendedTitle: 'Lean Cut Weekday Lunch Prep',
  ),
  MacroGoalPreset(
    name: 'Clean Bulk',
    subtitle: 'Calorie-dense muscle builder (~715 kcal/meal)',
    targetMacros: MacroNutrients(proteinGrams: 55, carbsGrams: 80, fatGrams: 20),
    recommendedTitle: 'High-Volume Muscle Prep',
  ),
  MacroGoalPreset(
    name: 'Balanced Daily',
    subtitle: 'Even energy split for workdays (~555 kcal/meal)',
    targetMacros: MacroNutrients(proteinGrams: 40, carbsGrams: 55, fatGrams: 19),
    recommendedTitle: 'Balanced Office Meal Boxes',
  ),
  MacroGoalPreset(
    name: 'Low-Carb / Keto',
    subtitle: 'Ultra-low net carbs, rich healthy fats (~550 kcal/meal)',
    targetMacros: MacroNutrients(proteinGrams: 42, carbsGrams: 12, fatGrams: 37),
    recommendedTitle: 'Keto Salmon & Greens Prep',
  ),
];

/// UAE delivery zones used by MacroPrep's Smart Relevance Router.
const List<String> kUaeDeliveryZones = [
  'Downtown Dubai',
  'Dubai Marina',
  'JLT',
  'Business Bay',
  'DIFC',
  'Palm Jumeirah',
  'Jumeirah',
  'Al Quoz',
  'Abu Dhabi Central',
];

/// Partner cloud kitchens available on the platform with UAE zones, certifications & SLA metrics.
const List<CloudKitchen> kPartnerCloudKitchens = [
  CloudKitchen(
    id: 'kitchen_greenflame',
    name: 'GreenFlame Cloud Kitchen',
    neighborhood: 'Downtown Dubai',
    specialties: ['High-Protein', 'Halal Certified', 'Precision Weighing'],
    rating: 4.9,
    dailyBoxCapacity: 45,
    certifications: {
      DietaryTag.highProtein,
      DietaryTag.halal,
      DietaryTag.glutenFree,
      DietaryTag.dairyFree,
      DietaryTag.lowSodium,
      DietaryTag.nutFree,
    },
    deliveryZones: [
      'Downtown Dubai',
      'DIFC',
      'Business Bay',
      'Al Quoz',
      'Jumeirah',
    ],
    isAcceptingOrders: true,
    avgResponseMinutes: 1.6,
    acceptanceRate: 0.94,
  ),
  CloudKitchen(
    id: 'kitchen_macroforge',
    name: 'MacroForge Prep Co.',
    neighborhood: 'Dubai Marina',
    specialties: ['Keto & Low-Carb', 'Allergen-Safe Line', 'Athletic Prep'],
    rating: 4.8,
    dailyBoxCapacity: 35,
    certifications: {
      DietaryTag.highProtein,
      DietaryTag.halal,
      DietaryTag.keto,
      DietaryTag.glutenFree,
      DietaryTag.dairyFree,
      DietaryTag.nutFree,
      DietaryTag.lowSodium,
    },
    deliveryZones: [
      'Dubai Marina',
      'JLT',
      'Palm Jumeirah',
      'Al Quoz',
      'Downtown Dubai',
    ],
    isAcceptingOrders: true,
    avgResponseMinutes: 2.1,
    acceptanceRate: 0.91,
  ),
  CloudKitchen(
    id: 'kitchen_verdant',
    name: 'Verdant Bowl Lab',
    neighborhood: 'Business Bay',
    specialties: ['Plant-Based', 'Gluten-Free', 'Organic Produce'],
    rating: 4.7,
    dailyBoxCapacity: 30,
    certifications: {
      DietaryTag.vegan,
      DietaryTag.halal,
      DietaryTag.glutenFree,
      DietaryTag.dairyFree,
      DietaryTag.lowSodium,
      DietaryTag.nutFree,
    },
    deliveryZones: [
      'Business Bay',
      'Downtown Dubai',
      'DIFC',
      'Jumeirah',
      'Dubai Marina',
    ],
    isAcceptingOrders: true,
    avgResponseMinutes: 2.8,
    acceptanceRate: 0.86,
  ),
];

const List<String> kDeliveryWindows = [
  '08:00 AM - 10:00 AM',
  '11:30 AM - 01:30 PM',
  '04:00 PM - 06:00 PM',
  '06:30 PM - 08:30 PM',
];

const List<String> kDeclineReasons = [
  'Key ingredient currently out of stock',
  'Macro target infeasible with selected foods',
  'Kitchen at full prep capacity for delivery slot',
  'Allergen cross-contamination risk in facility',
  'Requested delivery window unavailable',
];
