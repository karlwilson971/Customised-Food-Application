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
  });

  final String id;
  final String name;
  final String neighborhood;
  final List<String> specialties;
  final double rating;
  final int dailyBoxCapacity;
  final Set<DietaryTag> certifications;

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

  CloudKitchen copyWith({
    String? id,
    String? name,
    String? neighborhood,
    List<String>? specialties,
    double? rating,
    int? dailyBoxCapacity,
    Set<DietaryTag>? certifications,
  }) {
    return CloudKitchen(
      id: id ?? this.id,
      name: name ?? this.name,
      neighborhood: neighborhood ?? this.neighborhood,
      specialties: specialties ?? this.specialties,
      rating: rating ?? this.rating,
      dailyBoxCapacity: dailyBoxCapacity ?? this.dailyBoxCapacity,
      certifications: certifications ?? this.certifications,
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
      };

  factory CloudKitchen.fromJson(Map<String, dynamic> json) {
    final rawCerts = (json['certifications'] as List<dynamic>?) ?? const [];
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
    );
  }
}
