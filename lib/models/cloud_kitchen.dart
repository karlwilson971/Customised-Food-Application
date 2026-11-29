import 'package:flutter/foundation.dart';

import 'meal_request.dart';

/// Partner cloud kitchen or restaurant profile.
///
/// Internal ingredient inventory is owned by each kitchen; kitchens review
/// incoming requests and accept/quote only what they can fulfill.
@immutable
class CloudKitchen {
  const CloudKitchen({
    required this.id,
    required this.name,
    required this.neighborhood,
    required this.specialties,
    required this.rating,
    this.dailyBoxCapacity = 40,
    this.certifications = const {},
    this.deliveryZones = const [],
    this.isAcceptingOrders = true,
    this.avgResponseMinutes = 2.2,
    this.acceptanceRate = 0.85,
  });

  final String id;
  final String name;
  final String neighborhood;
  final List<String> specialties;
  final double rating;
  final int dailyBoxCapacity;
  final Set<DietaryTag> certifications;

  /// UAE / city delivery zones served by this kitchen (used by Smart Relevance Router).
  final List<String> deliveryZones;

  /// Live toggle controlled by the kitchen to pause/resume incoming routed offers.
  final bool isAcceptingOrders;

  /// Rolling average response time in minutes (target: <5.0 min turn SLA).
  final double avgResponseMinutes;

  /// Rolling acceptance reliability score (0.0 - 1.0).
  final double acceptanceRate;

  /// Checks whether this kitchen holds certifications matching key dietary tags.
  bool matchesDietaryTags(Set<DietaryTag> requiredTags) {
    for (final tag in requiredTags) {
      if ((tag == DietaryTag.halal ||
              tag == DietaryTag.vegan ||
              tag == DietaryTag.glutenFree ||
              tag == DietaryTag.nutFree) &&
          !certifications.contains(tag)) {
        return false;
      }
    }
    return true;
  }

  /// Checks whether this kitchen serves a given delivery zone or address string.
  bool servesZone(String zoneOrAddress) {
    final normalized = zoneOrAddress.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    if (neighborhood.toLowerCase().contains(normalized) ||
        normalized.contains(neighborhood.toLowerCase())) {
      return true;
    }
    return deliveryZones.any((z) {
      final lz = z.toLowerCase();
      return lz == normalized ||
          normalized.contains(lz) ||
          lz.contains(normalized);
    });
  }

  CloudKitchen copyWith({
    String? id,
    String? name,
    String? neighborhood,
    List<String>? specialties,
    double? rating,
    int? dailyBoxCapacity,
    Set<DietaryTag>? certifications,
    List<String>? deliveryZones,
    bool? isAcceptingOrders,
    double? avgResponseMinutes,
    double? acceptanceRate,
  }) {
    return CloudKitchen(
      id: id ?? this.id,
      name: name ?? this.name,
      neighborhood: neighborhood ?? this.neighborhood,
      specialties: specialties ?? this.specialties,
      rating: rating ?? this.rating,
      dailyBoxCapacity: dailyBoxCapacity ?? this.dailyBoxCapacity,
      certifications: certifications ?? this.certifications,
      deliveryZones: deliveryZones ?? this.deliveryZones,
      isAcceptingOrders: isAcceptingOrders ?? this.isAcceptingOrders,
      avgResponseMinutes: avgResponseMinutes ?? this.avgResponseMinutes,
      acceptanceRate: acceptanceRate ?? this.acceptanceRate,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'neighborhood': neighborhood,
        'specialties': specialties,
        'rating': rating,
        'dailyBoxCapacity': dailyBoxCapacity,
        'certifications': certifications.map((e) => e.name).toList(),
        'deliveryZones': deliveryZones,
        'isAcceptingOrders': isAcceptingOrders,
        'avgResponseMinutes': avgResponseMinutes,
        'acceptanceRate': acceptanceRate,
      };

  factory CloudKitchen.fromJson(Map<String, dynamic> json) {
    final rawCerts = (json['certifications'] as List<dynamic>?) ?? const [];
    final rawZones = (json['deliveryZones'] as List<dynamic>?) ?? const [];
    return CloudKitchen(
      id: json['id'] as String,
      name: json['name'] as String,
      neighborhood: json['neighborhood'] as String,
      specialties: List<String>.from(json['specialties'] as List<dynamic>),
      rating: (json['rating'] as num).toDouble(),
      dailyBoxCapacity: (json['dailyBoxCapacity'] as int?) ?? 40,
      certifications: rawCerts
          .map(
            (n) => DietaryTag.values.firstWhere(
              (t) => t.name == n,
              orElse: () => DietaryTag.highProtein,
            ),
          )
          .toSet(),
      deliveryZones: List<String>.from(rawZones),
      isAcceptingOrders: (json['isAcceptingOrders'] as bool?) ?? true,
      avgResponseMinutes:
          (json['avgResponseMinutes'] as num?)?.toDouble() ?? 2.2,
      acceptanceRate: (json['acceptanceRate'] as num?)?.toDouble() ?? 0.85,
    );
  }
}
