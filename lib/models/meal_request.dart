import 'package:flutter/foundation.dart';

import 'custom_meal.dart';
import 'food_item.dart';
import 'macro_nutrients.dart';
import 'negotiation.dart';

export 'custom_meal.dart';
export 'negotiation.dart';

enum MealRequestStatus {
  pending('Pending Review'),
  offersReceived('Offers Ready'),
  accepted('Confirmed & Paid'),
  prepping('Prepping'),
  packed('Weighed & Packed'),
  outForDelivery('Out for Delivery'),
  delivered('Delivered'),
  declined('Declined'),
  expired('Closed (Timed Out)');

  const MealRequestStatus(this.label);

  final String label;

  bool get isAwaitingDecision =>
      this == MealRequestStatus.pending ||
      this == MealRequestStatus.offersReceived;

  bool get isActiveFulfillment =>
      this == MealRequestStatus.accepted ||
      this == MealRequestStatus.prepping ||
      this == MealRequestStatus.packed ||
      this == MealRequestStatus.outForDelivery;

  bool get isTerminal =>
      this == MealRequestStatus.delivered ||
      this == MealRequestStatus.declined ||
      this == MealRequestStatus.expired;

  /// Returns the next fulfillment step in the cloud kitchen pipeline.
  MealRequestStatus? get nextFulfillmentStep => switch (this) {
        MealRequestStatus.accepted => MealRequestStatus.prepping,
        MealRequestStatus.prepping => MealRequestStatus.packed,
        MealRequestStatus.packed => MealRequestStatus.outForDelivery,
        MealRequestStatus.outForDelivery => MealRequestStatus.delivered,
        _ => null,
      };
}

enum DietaryTag {
  highProtein('High Protein'),
  glutenFree('Gluten-Free'),
  dairyFree('Dairy-Free'),
  halal('Halal'),
  vegan('Vegan'),
  keto('Keto'),
  lowSodium('Low Sodium'),
  nutFree('Nut-Free');

  const DietaryTag(this.label);

  final String label;
}

enum RecurrenceFrequency {
  oneTime('One-Time Batch'),
  weekly('Weekly Subscription'),
  biweekly('Every 2 Weeks');

  const RecurrenceFrequency(this.label);

  final String label;
}

enum KitchenOfferType {
  quote('Quote'),
  counterOffer('Counter-Offer'),
  decline('Declined');

  const KitchenOfferType(this.label);

  final String label;
}

/// A quote, counter-offer, or decline submitted by a Cloud Kitchen for a request.
@immutable
class KitchenOffer {
  const KitchenOffer({
    required this.id,
    required this.kitchenId,
    required this.kitchenName,
    required this.kitchenRating,
    required this.type,
    required this.createdAt,
    this.quotedPrice,
    this.estimatedPrepMinutes,
    this.declineReason,
    this.kitchenNote = '',
    this.proposedMeals,
    this.proposedItems,
  });

  final String id;
  final String kitchenId;
  final String kitchenName;
  final double kitchenRating;
  final KitchenOfferType type;
  final DateTime createdAt;
  final double? quotedPrice;
  final int? estimatedPrepMinutes;
  final String? declineReason;
  final String kitchenNote;

  /// Optional modified multi-meal list proposed by the kitchen in a counter-offer.
  final List<CustomMeal>? proposedMeals;

  /// Legacy/single-meal proposed items fallback.
  final List<FoodItem>? proposedItems;

  bool get isActionableQuote =>
      type == KitchenOfferType.quote || type == KitchenOfferType.counterOffer;

  MacroNutrients? get proposedPerMealMacros {
    if (proposedMeals != null && proposedMeals!.isNotEmpty) {
      final totalBoxes =
          proposedMeals!.fold<int>(0, (sum, m) => sum + m.quantity);
      if (totalBoxes <= 0) return MacroNutrients.zero;
      final totalMacros = proposedMeals!.fold<MacroNutrients>(
        MacroNutrients.zero,
        (sum, m) => sum + m.totalBatchMacros,
      );
      return totalMacros.scale(1.0 / totalBoxes);
    }
    final list = proposedItems;
    if (list == null) return null;
    return list.fold<MacroNutrients>(
      MacroNutrients.zero,
      (sum, item) => sum + item.macros,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kitchenId': kitchenId,
        'kitchenName': kitchenName,
        'kitchenRating': kitchenRating,
        'type': type.name,
        'createdAt': createdAt.toIso8601String(),
        'quotedPrice': quotedPrice,
        'estimatedPrepMinutes': estimatedPrepMinutes,
        'declineReason': declineReason,
        'kitchenNote': kitchenNote,
        'proposedMeals': proposedMeals?.map((m) => m.toJson()).toList(),
        'proposedItems': proposedItems?.map((i) => i.toJson()).toList(),
      };

  factory KitchenOffer.fromJson(Map<String, dynamic> json) {
    final rawMeals = json['proposedMeals'] as List<dynamic>?;
    final rawItems = json['proposedItems'] as List<dynamic>?;
    return KitchenOffer(
      id: json['id'] as String,
      kitchenId: json['kitchenId'] as String,
      kitchenName: json['kitchenName'] as String,
      kitchenRating: (json['kitchenRating'] as num?)?.toDouble() ?? 4.8,
      type: KitchenOfferType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => KitchenOfferType.quote,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
      quotedPrice: (json['quotedPrice'] as num?)?.toDouble(),
      estimatedPrepMinutes: json['estimatedPrepMinutes'] as int?,
      declineReason: json['declineReason'] as String?,
      kitchenNote: (json['kitchenNote'] as String?) ?? '',
      proposedMeals: rawMeals
          ?.map((e) => CustomMeal.fromJson(e as Map<String, dynamic>))
          .toList(),
      proposedItems: rawItems
          ?.map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Payment confirmation record generated when a customer confirms & pays for an offer.
@immutable
class PaymentReceipt {
  const PaymentReceipt({
    required this.transactionId,
    required this.methodLabel,
    required this.subtotal,
    required this.serviceFee,
    required this.deliveryFee,
    required this.tax,
    required this.totalPaid,
    required this.paidAt,
  });

  final String transactionId;
  final String methodLabel;
  final double subtotal;
  final double serviceFee;
  final double deliveryFee;
  final double tax;
  final double totalPaid;
  final DateTime paidAt;

  Map<String, dynamic> toJson() => {
        'transactionId': transactionId,
        'methodLabel': methodLabel,
        'subtotal': subtotal,
        'serviceFee': serviceFee,
        'deliveryFee': deliveryFee,
        'tax': tax,
        'totalPaid': totalPaid,
        'paidAt': paidAt.toIso8601String(),
      };

  factory PaymentReceipt.fromJson(Map<String, dynamic> json) {
    return PaymentReceipt(
      transactionId: json['transactionId'] as String,
      methodLabel: json['methodLabel'] as String,
      subtotal: (json['subtotal'] as num).toDouble(),
      serviceFee: (json['serviceFee'] as num).toDouble(),
      deliveryFee: (json['deliveryFee'] as num).toDouble(),
      tax: (json['tax'] as num).toDouble(),
      totalPaid: (json['totalPaid'] as num).toDouble(),
      paidAt: DateTime.parse(json['paidAt'] as String),
    );
  }
}

@immutable
class MealRequest {
  const MealRequest({
    required this.id,
    required this.title,
    required this.customerName,
    required this.deliveryAddress,
    required this.createdAt,
    required this.deliveryDate,
    required this.deliveryWindow,
    required this.meals,
    this.targetMacros,
    this.dietaryTags = const {},
    this.allergies = '',
    this.prepInstructions = '',
    this.status = MealRequestStatus.pending,
    this.offers = const [],
    this.acceptedOfferId,
    this.paymentReceipt,
    this.recurrence = RecurrenceFrequency.oneTime,
    this.isFavorite = false,
    this.negotiationRound = 0,
    this.awaitingTurn = NegotiationTurn.restaurant,
    DateTime? turnStartedAt,
    this.negotiationHistory = const [],
    this.deliveryZone = '',
    this.routedKitchenIds = const [],
    this.routingSummary = '',
  }) : turnStartedAt = turnStartedAt ?? createdAt;

  final String id;
  final String title;
  final String customerName;
  final String deliveryAddress;
  final DateTime createdAt;
  final DateTime deliveryDate;
  final String deliveryWindow;

  /// One or more distinct custom meals in this prep request (e.g., Breakfast, Lunch, Dinner).
  final List<CustomMeal> meals;
  final MacroNutrients? targetMacros;
  final Set<DietaryTag> dietaryTags;
  final String allergies;
  final String prepInstructions;
  final MealRequestStatus status;
  final List<KitchenOffer> offers;
  final String? acceptedOfferId;
  final PaymentReceipt? paymentReceipt;
  final RecurrenceFrequency recurrence;
  final bool isFavorite;

  /// Number of back-and-forth alternative exchanges used (0 to [kMaxNegotiationExchanges]).
  final int negotiationRound;

  /// Which party currently has the 5-minute clock ticking.
  final NegotiationTurn awaitingTurn;

  /// Timestamp when the current party's 5-minute response clock started.
  final DateTime turnStartedAt;

  /// Chronological back-and-forth alternative thread.
  final List<NegotiationEntry> negotiationHistory;

  /// UAE / city delivery zone selected by customer for Smart Relevance Routing.
  final String deliveryZone;

  /// Partner kitchen IDs chosen by MacroPrep's relevance router for this request.
  /// Empty list means visible to all partner kitchens (legacy/broadcast fallback).
  final List<String> routedKitchenIds;

  /// Human-readable summary of why this request was routed to those kitchens.
  final String routingSummary;

  bool isRoutedToKitchen(String kitchenId) {
    if (routedKitchenIds.isEmpty) return true;
    return routedKitchenIds.contains(kitchenId);
  }

  DateTime get turnExpiresAt => turnStartedAt.add(kNegotiationTurnTimeout);

  bool get canSendAnotherAlternative =>
      status.isAwaitingDecision && negotiationRound < kMaxNegotiationExchanges;

  int get remainingExchanges =>
      (kMaxNegotiationExchanges - negotiationRound).clamp(
        0,
        kMaxNegotiationExchanges,
      );

  Duration remainingTurnTime({DateTime? now}) {
    if (!status.isAwaitingDecision || awaitingTurn == NegotiationTurn.none) {
      return Duration.zero;
    }
    final diff = turnExpiresAt.difference(now ?? DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isTurnExpired({DateTime? now}) {
    if (!status.isAwaitingDecision || awaitingTurn == NegotiationTurn.none) {
      return false;
    }
    return (now ?? DateTime.now()).isAfter(turnExpiresAt);
  }

  /// Total number of meal boxes across all distinct [meals].
  int get mealCount => meals.fold<int>(0, (sum, m) => sum + m.quantity);

  /// Distinct meal count (e.g., 3 meals: Breakfast, Lunch, Dinner).
  int get distinctMealCount => meals.length;

  /// Flattened list of all food items across all meals (useful for search & stock checks).
  List<FoodItem> get items =>
      meals.expand((m) => m.items).toList(growable: false);

  /// Combined macros of one serving of each distinct meal (e.g. full day's menu).
  MacroNutrients get combinedDistinctMealsMacros {
    return meals.fold<MacroNutrients>(
      MacroNutrients.zero,
      (sum, meal) => sum + meal.perBoxMacros,
    );
  }

  /// Average macronutrients per single meal box across this request.
  MacroNutrients get perMealMacros {
    if (meals.isEmpty) return MacroNutrients.zero;
    if (meals.length == 1) return meals.first.perBoxMacros;
    final boxes = mealCount;
    if (boxes <= 0) return MacroNutrients.zero;
    return totalBatchMacros.scale(1.0 / boxes);
  }

  /// Total macronutrients across every box of every meal in this batch.
  MacroNutrients get totalBatchMacros {
    return meals.fold<MacroNutrients>(
      MacroNutrients.zero,
      (sum, meal) => sum + meal.totalBatchMacros,
    );
  }

  /// Average net food weight per single meal box in grams.
  double get perMealWeightGrams {
    final boxes = mealCount;
    if (boxes <= 0) return 0;
    return totalBatchWeightGrams / boxes;
  }

  /// Total food weight across all boxes of all meals in grams.
  double get totalBatchWeightGrams {
    return meals.fold<double>(
      0.0,
      (sum, meal) => sum + (meal.perBoxWeightGrams * meal.quantity),
    );
  }

  /// Whether the average box macros stay within +/- 10% of target calories (when set).
  bool get isWithinMacroTarget {
    final target = targetMacros;
    if (target == null || target.calories <= 0) return true;
    final diffRatio =
        (perMealMacros.calories - target.calories).abs() / target.calories;
    return diffRatio <= 0.10;
  }

  bool get hasAllergies => allergies.trim().isNotEmpty;

  /// All active quotes/counter-offers from cloud kitchens.
  List<KitchenOffer> get activeQuotes =>
      offers.where((o) => o.isActionableQuote).toList(growable: false);

  /// The winning offer accepted by the customer.
  KitchenOffer? get acceptedOffer {
    if (acceptedOfferId != null) {
      for (final offer in offers) {
        if (offer.id == acceptedOfferId) return offer;
      }
    }
    return null;
  }

  /// Primary decision summary (accepted offer if confirmed, else latest offer/decline).
  KitchenOffer? get primaryDecision {
    if (acceptedOffer != null) return acceptedOffer;
    if (offers.isEmpty) return null;
    return offers.last;
  }

  KitchenOffer? offerFromKitchen(String kitchenId) {
    for (final offer in offers) {
      if (offer.kitchenId == kitchenId) return offer;
    }
    return null;
  }

  MealRequest copyWith({
    String? id,
    String? title,
    String? customerName,
    String? deliveryAddress,
    DateTime? createdAt,
    DateTime? deliveryDate,
    String? deliveryWindow,
    List<CustomMeal>? meals,
    MacroNutrients? targetMacros,
    bool clearTargetMacros = false,
    Set<DietaryTag>? dietaryTags,
    String? allergies,
    String? prepInstructions,
    MealRequestStatus? status,
    List<KitchenOffer>? offers,
    String? acceptedOfferId,
    bool clearAcceptedOfferId = false,
    PaymentReceipt? paymentReceipt,
    bool clearPaymentReceipt = false,
    RecurrenceFrequency? recurrence,
    bool? isFavorite,
    int? negotiationRound,
    NegotiationTurn? awaitingTurn,
    DateTime? turnStartedAt,
    List<NegotiationEntry>? negotiationHistory,
    String? deliveryZone,
    List<String>? routedKitchenIds,
    String? routingSummary,
  }) {
    return MealRequest(
      id: id ?? this.id,
      title: title ?? this.title,
      customerName: customerName ?? this.customerName,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      createdAt: createdAt ?? this.createdAt,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      deliveryWindow: deliveryWindow ?? this.deliveryWindow,
      meals: meals ?? this.meals,
      targetMacros:
          clearTargetMacros ? null : (targetMacros ?? this.targetMacros),
      dietaryTags: dietaryTags ?? this.dietaryTags,
      allergies: allergies ?? this.allergies,
      prepInstructions: prepInstructions ?? this.prepInstructions,
      status: status ?? this.status,
      offers: offers ?? this.offers,
      acceptedOfferId: clearAcceptedOfferId
          ? null
          : (acceptedOfferId ?? this.acceptedOfferId),
      paymentReceipt: clearPaymentReceipt
          ? null
          : (paymentReceipt ?? this.paymentReceipt),
      recurrence: recurrence ?? this.recurrence,
      isFavorite: isFavorite ?? this.isFavorite,
      negotiationRound: negotiationRound ?? this.negotiationRound,
      awaitingTurn: awaitingTurn ?? this.awaitingTurn,
      turnStartedAt: turnStartedAt ?? this.turnStartedAt,
      negotiationHistory: negotiationHistory ?? this.negotiationHistory,
      deliveryZone: deliveryZone ?? this.deliveryZone,
      routedKitchenIds: routedKitchenIds ?? this.routedKitchenIds,
      routingSummary: routingSummary ?? this.routingSummary,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'customerName': customerName,
        'deliveryAddress': deliveryAddress,
        'createdAt': createdAt.toIso8601String(),
        'deliveryDate': deliveryDate.toIso8601String(),
        'deliveryWindow': deliveryWindow,
        'meals': meals.map((m) => m.toJson()).toList(),
        'targetMacros': targetMacros?.toJson(),
        'dietaryTags': dietaryTags.map((e) => e.name).toList(),
        'allergies': allergies,
        'prepInstructions': prepInstructions,
        'status': status.name,
        'offers': offers.map((e) => e.toJson()).toList(),
        'acceptedOfferId': acceptedOfferId,
        'paymentReceipt': paymentReceipt?.toJson(),
        'recurrence': recurrence.name,
        'isFavorite': isFavorite,
        'negotiationRound': negotiationRound,
        'awaitingTurn': awaitingTurn.name,
        'turnStartedAt': turnStartedAt.toIso8601String(),
        'negotiationHistory':
            negotiationHistory.map((e) => e.toJson()).toList(),
        'deliveryZone': deliveryZone,
        'routedKitchenIds': routedKitchenIds,
        'routingSummary': routingSummary,
      };

  factory MealRequest.fromJson(Map<String, dynamic> json) {
    final rawTarget = json['targetMacros'] as Map<String, dynamic>?;
    final rawReceipt = json['paymentReceipt'] as Map<String, dynamic>?;
    final rawTags = (json['dietaryTags'] as List<dynamic>?) ?? const [];
    final rawOffers = (json['offers'] as List<dynamic>?) ?? const [];

    // Backwards-compatible migration from legacy single-meal snapshots
    final List<CustomMeal> parsedMeals;
    if (json['meals'] != null) {
      parsedMeals = (json['meals'] as List<dynamic>)
          .map((e) => CustomMeal.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      final legacyItems = ((json['items'] as List<dynamic>?) ?? const [])
          .map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
          .toList();
      parsedMeals = [
        CustomMeal(
          id: 'meal_legacy_${json['id']}',
          name: (json['title'] as String?) ?? 'Meal 1',
          quantity: (json['mealCount'] as int?) ?? 1,
          items: legacyItems,
          targetMacros:
              rawTarget != null ? MacroNutrients.fromJson(rawTarget) : null,
        ),
      ];
    }

    final rawHistory = (json['negotiationHistory'] as List<dynamic>?) ?? const [];
    final createdAt = DateTime.parse(json['createdAt'] as String);
    final rawTurnStart = json['turnStartedAt'] as String?;

    return MealRequest(
      id: json['id'] as String,
      title: json['title'] as String,
      customerName: json['customerName'] as String,
      deliveryAddress: json['deliveryAddress'] as String,
      createdAt: createdAt,
      deliveryDate: DateTime.parse(json['deliveryDate'] as String),
      deliveryWindow: json['deliveryWindow'] as String,
      meals: parsedMeals,
      targetMacros:
          rawTarget != null ? MacroNutrients.fromJson(rawTarget) : null,
      dietaryTags: rawTags
          .map(
            (name) => DietaryTag.values.firstWhere(
              (t) => t.name == name,
              orElse: () => DietaryTag.highProtein,
            ),
          )
          .toSet(),
      allergies: (json['allergies'] as String?) ?? '',
      prepInstructions: (json['prepInstructions'] as String?) ?? '',
      status: MealRequestStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => MealRequestStatus.pending,
      ),
      offers: rawOffers
          .map((e) => KitchenOffer.fromJson(e as Map<String, dynamic>))
          .toList(),
      acceptedOfferId: json['acceptedOfferId'] as String?,
      paymentReceipt:
          rawReceipt != null ? PaymentReceipt.fromJson(rawReceipt) : null,
      recurrence: RecurrenceFrequency.values.firstWhere(
        (r) => r.name == json['recurrence'],
        orElse: () => RecurrenceFrequency.oneTime,
      ),
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      negotiationRound: (json['negotiationRound'] as int?) ?? 0,
      awaitingTurn: NegotiationTurn.values.firstWhere(
        (t) => t.name == json['awaitingTurn'],
        orElse: () => NegotiationTurn.restaurant,
      ),
      turnStartedAt:
          rawTurnStart != null ? DateTime.parse(rawTurnStart) : createdAt,
      negotiationHistory: rawHistory
          .map((e) => NegotiationEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      deliveryZone: (json['deliveryZone'] as String?) ?? '',
      routedKitchenIds:
          List<String>.from((json['routedKitchenIds'] as List<dynamic>?) ?? const []),
      routingSummary: (json['routingSummary'] as String?) ?? '',
    );
  }
}
