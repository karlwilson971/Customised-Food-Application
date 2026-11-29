import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/food_catalog.dart';
import '../models/food_item.dart';

class _IndexedIngredient {
  const _IndexedIngredient({
    required this.template,
    required this.nameLower,
    required this.searchableLower,
    required this.isCurated,
  });

  final FoodTemplate template;
  final String nameLower;
  final String searchableLower;
  final bool isCurated;
}

/// Loads, pre-indexes, and searches the bundled 8,900+ item Ingredient Master JSON
/// (`assets/data/ingredient_master.json`) for instant MyFitnessPal-style autocomplete.
class IngredientMasterService {
  IngredientMasterService({List<FoodTemplate>? initialItems}) {
    _rebuildIndex(initialItems ?? kFoodCatalog);
  }

  static const String assetPath = 'assets/data/ingredient_master.json';

  List<FoodTemplate> _items = const [];
  List<_IndexedIngredient> _index = const [];
  bool _loadedFromAsset = false;

  bool get isLoadedFromAsset => _loadedFromAsset;
  int get totalCount => _items.length;
  List<FoodTemplate> get items => _items;

  void _rebuildIndex(List<FoodTemplate> source) {
    _items = List<FoodTemplate>.unmodifiable(source);
    _index = source.map((tpl) {
      final nameLower = tpl.name.toLowerCase();
      final aliasBlob = tpl.aliases.isEmpty
          ? ''
          : ' ${tpl.aliases.map((a) => a.toLowerCase()).join(' ')}';
      return _IndexedIngredient(
        template: tpl,
        nameLower: nameLower,
        searchableLower: '$nameLower$aliasBlob',
        isCurated: tpl.id.startsWith('ing_') || tpl.id.startsWith('tpl_'),
      );
    }).toList(growable: false);
  }

  /// Loads the Ingredient Master JSON file from Flutter assets (idempotent).
  Future<void> load({AssetBundle? bundle}) async {
    if (_loadedFromAsset) return;
    try {
      final source = bundle ?? rootBundle;
      final raw = await source.loadString(assetPath);
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded
          .map((e) => FoodTemplate.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
      if (parsed.isNotEmpty) {
        _rebuildIndex(parsed);
        _loadedFromAsset = true;
      }
    } catch (_) {
      // Keep synchronous fallback in isolated tests without asset bundle.
    }
  }

  /// Fast ranked autocomplete search over 8,900+ deduplicated ingredients.
  ///
  /// Supports optional [category] filtering (e.g. condiments-only).
  List<FoodTemplate> search(
    String rawQuery, {
    FoodCategory? category,
    int limit = 12,
  }) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) {
      if (category == null) {
        return _items.take(limit).toList(growable: false);
      }
      return _items
          .where((tpl) => tpl.category == category)
          .take(limit)
          .toList(growable: false);
    }

    final tokens =
        query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final scored = <(FoodTemplate, int)>[];

    for (final entry in _index) {
      if (category != null && entry.template.category != category) continue;

      bool allMatch = true;
      for (final tok in tokens) {
        if (!entry.searchableLower.contains(tok)) {
          allMatch = false;
          break;
        }
      }
      if (!allMatch) continue;

      int score = entry.isCurated ? 30 : 10;
      if (entry.nameLower == query) {
        score += 120;
      } else if (entry.nameLower.startsWith(query)) {
        score += 85;
      } else if (entry.nameLower.contains(query)) {
        score += 55;
      } else if (tokens.every((tok) => entry.nameLower.contains(tok))) {
        score += 40;
      }

      // Prefer shorter, cleaner everyday names when scores tie
      if (entry.nameLower.length <= 28) score += 8;

      scored.add((entry.template, score));
    }

    scored.sort((a, b) {
      final diff = b.$2.compareTo(a.$2);
      if (diff != 0) return diff;
      final lenDiff = a.$1.name.length.compareTo(b.$1.name.length);
      if (lenDiff != 0) return lenDiff;
      return a.$1.name.compareTo(b.$1.name);
    });

    return scored.take(limit).map((e) => e.$1).toList(growable: false);
  }
}
