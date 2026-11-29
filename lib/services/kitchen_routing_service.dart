import 'package:flutter/foundation.dart';

import '../models/cloud_kitchen.dart';
import '../models/meal_request.dart';

/// Scored match produced by [KitchenRoutingService] for a specific partner kitchen.
@immutable
class RoutedKitchenMatch {
  const RoutedKitchenMatch({
    required this.kitchen,
    required this.score,
    required this.zoneMatched,
    required this.reasons,
  });

  final CloudKitchen kitchen;

  /// Relevance score from 0 to 100.
  final int score;

  final bool zoneMatched;
  final List<String> reasons;
}

/// Phase 1 Smart Relevance Router.
///
/// Selects only the top matching partner kitchens for each custom customer
/// request based on live availability, UAE delivery zone, dietary
/// certifications, capacity, and <5-minute response SLA — without touching
/// internal kitchen ingredient inventory.
class KitchenRoutingService {
  const KitchenRoutingService();

  static const int defaultMaxKitchens = 3;

  List<RoutedKitchenMatch> rankMatchingKitchens({
    required List<CloudKitchen> kitchens,
    required Set<DietaryTag> dietaryTags,
    required int mealCount,
    String deliveryZone = '',
    String deliveryAddress = '',
    int maxKitchens = defaultMaxKitchens,
  }) {
    final matches = <RoutedKitchenMatch>[];
    final zoneQuery =
        deliveryZone.trim().isNotEmpty ? deliveryZone.trim() : deliveryAddress;

    for (final kitchen in kitchens) {
      // Hard Gate 1: Kitchen must currently be online & accepting custom orders.
      if (!kitchen.isAcceptingOrders) continue;

      // Hard Gate 2: Kitchen must hold mandatory safety/dietary certifications.
      if (!kitchen.matchesDietaryTags(dietaryTags)) continue;

      // Hard Gate 3: Kitchen daily box capacity must fit this batch.
      if (mealCount > kitchen.dailyBoxCapacity) continue;

      final reasons = <String>[];
      var score = 0;

      // 1. Delivery Zone & Geofence Fit (up to 35 pts)
      final zoneMatched =
          zoneQuery.trim().isNotEmpty && kitchen.servesZone(zoneQuery);
      if (zoneMatched) {
        score += 35;
        final label = deliveryZone.trim().isNotEmpty
            ? deliveryZone.trim()
            : kitchen.neighborhood;
        reasons.add('Serves $label');
      } else if (zoneQuery.trim().isEmpty) {
        score += 20;
        reasons.add(kitchen.neighborhood);
      } else {
        score += 10;
        reasons.add('Nearby (${kitchen.neighborhood})');
      }

      // 2. 5-Minute Turn SLA Speed (up to 25 pts)
      if (kitchen.avgResponseMinutes <= 2.0) {
        score += 25;
        reasons.add(
          'Fast ${kitchen.avgResponseMinutes.toStringAsFixed(1)}m avg reply',
        );
      } else if (kitchen.avgResponseMinutes <= 3.5) {
        score += 18;
        reasons.add(
          '${kitchen.avgResponseMinutes.toStringAsFixed(1)}m avg reply',
        );
      } else if (kitchen.avgResponseMinutes <= 5.0) {
        score += 10;
      }

      // 3. Acceptance Reliability (up to 20 pts)
      score += (kitchen.acceptanceRate.clamp(0.0, 1.0) * 20).round();

      // 4. Dietary / Specialty Fit + Rating (up to 20 pts)
      final matchedCertCount =
          dietaryTags.where(kitchen.certifications.contains).length;
      if (dietaryTags.isNotEmpty && matchedCertCount > 0) {
        score += (matchedCertCount * 4).clamp(0, 10);
        final certNames = dietaryTags
            .where(kitchen.certifications.contains)
            .take(2)
            .map((t) => t.label)
            .join(' & ');
        reasons.add('$certNames verified');
      } else {
        score += 5;
      }
      score += ((kitchen.rating - 3.5).clamp(0.0, 1.5) / 1.5 * 10).round();

      matches.add(
        RoutedKitchenMatch(
          kitchen: kitchen,
          score: score.clamp(0, 100),
          zoneMatched: zoneMatched,
          reasons: List<String>.unmodifiable(reasons),
        ),
      );
    }

    matches.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      return a.kitchen.avgResponseMinutes
          .compareTo(b.kitchen.avgResponseMinutes);
    });

    return matches.take(maxKitchens).toList(growable: false);
  }

  /// Convenience helper to evaluate an existing [MealRequest].
  List<RoutedKitchenMatch> routeRequest({
    required MealRequest request,
    required List<CloudKitchen> kitchens,
    int maxKitchens = defaultMaxKitchens,
  }) {
    return rankMatchingKitchens(
      kitchens: kitchens,
      dietaryTags: request.dietaryTags,
      mealCount: request.mealCount,
      deliveryZone: request.deliveryZone,
      deliveryAddress: request.deliveryAddress,
      maxKitchens: maxKitchens,
    );
  }
}
