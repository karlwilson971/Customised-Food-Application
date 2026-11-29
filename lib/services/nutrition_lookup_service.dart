import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/food_item.dart';
import '../models/macro_nutrients.dart';

class NutritionSearchResult {
  const NutritionSearchResult({
    required this.templates,
    required this.fromLiveApi,
    this.statusNote,
  });

  final List<FoodTemplate> templates;
  final bool fromLiveApi;
  final String? statusNote;
}

/// Searches the public Open Food Facts API (no API key required) by food name
/// or barcode, with graceful fallback to an offline USDA-aligned reference set.
class NutritionLookupService {
  NutritionLookupService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static final RegExp _barcodePattern = RegExp(r'^\d{8,14}$');

  static bool looksLikeBarcode(String query) =>
      _barcodePattern.hasMatch(query.trim());

  Future<NutritionSearchResult> search(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      return const NutritionSearchResult(
        templates: [],
        fromLiveApi: false,
      );
    }

    try {
      if (looksLikeBarcode(query)) {
        final product = await _fetchByBarcode(query);
        if (product != null) {
          return NutritionSearchResult(
            templates: [product],
            fromLiveApi: true,
            statusNote: 'Verified barcode via Open Food Facts',
          );
        }
        return const NutritionSearchResult(
          templates: [],
          fromLiveApi: true,
          statusNote: 'No Open Food Facts entry found for that barcode',
        );
      }

      final uri = Uri.https(
        'world.openfoodfacts.org',
        '/cgi/search.pl',
        {
          'search_terms': query,
          'search_simple': '1',
          'action': 'process',
          'json': '1',
          'page_size': '12',
          'fields': 'code,product_name,brands,nutriments,categories_tags',
        },
      );

      final response = await _client
          .get(uri, headers: const {'User-Agent': 'MacroPrepMobileApp/1.0'})
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final products = (decoded['products'] as List<dynamic>?) ?? const [];
        final parsed = <FoodTemplate>[];
        for (final entry in products) {
          final tpl = _parseProduct(entry as Map<String, dynamic>);
          if (tpl != null) parsed.add(tpl);
        }
        if (parsed.isNotEmpty) {
          return NutritionSearchResult(
            templates: parsed,
            fromLiveApi: true,
            statusNote: 'Live results from Open Food Facts',
          );
        }
      }
    } catch (_) {
      // Fall back smoothly to expanded offline USDA entries if offline/blocked.
    }

    final fallback = _searchOfflineUsda(query);
    return NutritionSearchResult(
      templates: fallback,
      fromLiveApi: false,
      statusNote: fallback.isNotEmpty
          ? 'Showing offline USDA nutrition reference'
          : 'No matching foods found offline',
    );
  }

  Future<FoodTemplate?> _fetchByBarcode(String barcode) async {
    final uri = Uri.https(
      'world.openfoodfacts.org',
      '/api/v2/product/$barcode.json',
      {'fields': 'code,product_name,brands,nutriments,categories_tags'},
    );
    final response = await _client
        .get(uri, headers: const {'User-Agent': 'MacroPrepMobileApp/1.0'})
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (decoded['status'] != 1 || decoded['product'] == null) return null;
    return _parseProduct(decoded['product'] as Map<String, dynamic>);
  }

  static FoodTemplate? _parseProduct(Map<String, dynamic> map) {
    final rawName = (map['product_name'] as String?)?.trim() ?? '';
    if (rawName.isEmpty) return null;
    final nutriments = map['nutriments'] as Map<String, dynamic>?;
    if (nutriments == null) return null;

    final p = _num(nutriments['proteins_100g']);
    final c = _num(nutriments['carbohydrates_100g']);
    final f = _num(nutriments['fat_100g']);
    if (p == null && c == null && f == null) return null;

    final macros = MacroNutrients(
      proteinGrams: (p ?? 0).clamp(0, 100),
      carbsGrams: (c ?? 0).clamp(0, 100),
      fatGrams: (f ?? 0).clamp(0, 100),
    );
    if (macros.calories <= 0) return null;

    final code = (map['code'] as String?)?.trim();
    final brand = (map['brands'] as String?)?.split(',').first.trim();

    return FoodTemplate(
      id: 'off_${code ?? rawName.hashCode}',
      name: rawName,
      brand: (brand != null && brand.isNotEmpty) ? brand : null,
      barcode: code,
      category: _inferCategory(macros),
      defaultPortionGrams: 100,
      macrosPer100g: macros,
      sourceLabel: 'Open Food Facts',
    );
  }

  static double? _num(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static FoodCategory _inferCategory(MacroNutrients per100g) {
    if (per100g.proteinGrams >= 14 &&
        per100g.proteinGrams >= per100g.carbsGrams) {
      return FoodCategory.protein;
    }
    if (per100g.fatGrams >= 20 && per100g.fatGrams > per100g.proteinGrams) {
      return FoodCategory.healthyFat;
    }
    if (per100g.carbsGrams >= 15) {
      return FoodCategory.carbohydrate;
    }
    return FoodCategory.custom;
  }

  static List<FoodTemplate> _searchOfflineUsda(String query) {
    final lower = query.toLowerCase();
    return _kOfflineUsdaExtended
        .where(
          (tpl) =>
              tpl.name.toLowerCase().contains(lower) ||
              (tpl.brand?.toLowerCase().contains(lower) ?? false) ||
              (tpl.barcode?.contains(lower) ?? false),
        )
        .toList(growable: false);
  }
}

const List<FoodTemplate> _kOfflineUsdaExtended = [
  FoodTemplate(
    id: 'usda_sea_bass',
    name: 'Grilled Mediterranean Sea Bass',
    category: FoodCategory.protein,
    defaultPortionGrams: 160,
    macrosPer100g:
        MacroNutrients(proteinGrams: 23.6, carbsGrams: 0.0, fatGrams: 2.6),
    suggestedPrep: 'Lemon herbs, oven baked',
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_cottage_cheese',
    name: 'Low-Fat 2% Cottage Cheese',
    category: FoodCategory.protein,
    defaultPortionGrams: 150,
    macrosPer100g:
        MacroNutrients(proteinGrams: 11.1, carbsGrams: 3.4, fatGrams: 2.3),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_greek_yogurt',
    name: '0% Nonfat Greek Yogurt',
    category: FoodCategory.protein,
    defaultPortionGrams: 170,
    macrosPer100g:
        MacroNutrients(proteinGrams: 10.3, carbsGrams: 3.6, fatGrams: 0.4),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_basmati_rice',
    name: 'Steamed White Basmati Rice',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 180,
    macrosPer100g:
        MacroNutrients(proteinGrams: 3.5, carbsGrams: 25.2, fatGrams: 0.4),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_lentils',
    name: 'Simmered Green Lentils',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 160,
    macrosPer100g:
        MacroNutrients(proteinGrams: 9.0, carbsGrams: 20.1, fatGrams: 0.4),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_edamame',
    name: 'Shelled Steamed Edamame',
    category: FoodCategory.protein,
    defaultPortionGrams: 120,
    macrosPer100g:
        MacroNutrients(proteinGrams: 11.9, carbsGrams: 8.9, fatGrams: 5.2),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_peanut_butter',
    name: 'Natural Unsalted Peanut Butter',
    category: FoodCategory.healthyFat,
    defaultPortionGrams: 20,
    macrosPer100g:
        MacroNutrients(proteinGrams: 25.0, carbsGrams: 20.0, fatGrams: 50.0),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_chia_seeds',
    name: 'Organic Black Chia Seeds',
    category: FoodCategory.healthyFat,
    defaultPortionGrams: 20,
    macrosPer100g:
        MacroNutrients(proteinGrams: 16.5, carbsGrams: 42.1, fatGrams: 30.7),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_cod_fillet',
    name: 'Herb-Baked Atlantic Cod',
    category: FoodCategory.protein,
    defaultPortionGrams: 180,
    macrosPer100g:
        MacroNutrients(proteinGrams: 22.8, carbsGrams: 0.0, fatGrams: 0.9),
    sourceLabel: 'USDA Reference',
  ),
  FoodTemplate(
    id: 'usda_chickpeas',
    name: 'Roasted Spiced Chickpeas',
    category: FoodCategory.carbohydrate,
    defaultPortionGrams: 140,
    macrosPer100g:
        MacroNutrients(proteinGrams: 8.9, carbsGrams: 27.4, fatGrams: 2.6),
    sourceLabel: 'USDA Reference',
  ),
];
