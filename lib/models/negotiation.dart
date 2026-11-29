import 'package:flutter/foundation.dart';

import 'custom_meal.dart';
import 'user_account.dart';

/// Maximum back-and-forth alternative exchanges allowed between user and restaurant.
const int kMaxNegotiationExchanges = 3;

/// Each side has 5 minutes to respond before the order automatically closes.
const Duration kNegotiationTurnTimeout = Duration(minutes: 5);

enum NegotiationTurn {
  restaurant('Restaurant Turn'),
  customer('User Turn'),
  none('Closed');

  const NegotiationTurn(this.label);

  final String label;
}

/// One step in the bounded back-and-forth negotiation history between user and restaurant.
@immutable
class NegotiationEntry {
  const NegotiationEntry({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.timestamp,
    required this.roundNumber,
    required this.message,
    this.quotedPrice,
    this.proposedMeals,
  });

  final String id;
  final AppRole senderRole;
  final String senderName;
  final DateTime timestamp;
  final int roundNumber;
  final String message;
  final double? quotedPrice;
  final List<CustomMeal>? proposedMeals;

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderRole': senderRole.name,
        'senderName': senderName,
        'timestamp': timestamp.toIso8601String(),
        'roundNumber': roundNumber,
        'message': message,
        'quotedPrice': quotedPrice,
        'proposedMeals': proposedMeals?.map((m) => m.toJson()).toList(),
      };

  factory NegotiationEntry.fromJson(Map<String, dynamic> json) {
    final rawMeals = json['proposedMeals'] as List<dynamic>?;
    return NegotiationEntry(
      id: json['id'] as String,
      senderRole: AppRole.values.firstWhere(
        (r) => r.name == json['senderRole'],
        orElse: () => AppRole.cloudKitchen,
      ),
      senderName: json['senderName'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      roundNumber: (json['roundNumber'] as int?) ?? 1,
      message: (json['message'] as String?) ?? '',
      quotedPrice: (json['quotedPrice'] as num?)?.toDouble(),
      proposedMeals: rawMeals
          ?.map((e) => CustomMeal.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
