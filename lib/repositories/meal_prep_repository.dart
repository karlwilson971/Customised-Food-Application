import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/analytics_event.dart';
import '../models/app_notification.dart';
import '../models/cloud_kitchen.dart';
import '../models/meal_request.dart';
import '../models/user_account.dart';

class MealPrepSnapshot {
  const MealPrepSnapshot({
    required this.requests,
    required this.kitchens,
    required this.notifications,
    required this.events,
    required this.activeKitchenId,
    required this.idSequence,
    this.currentUser,
  });

  final List<MealRequest> requests;
  final List<CloudKitchen> kitchens;
  final List<AppNotification> notifications;
  final List<AnalyticsEvent> events;
  final String activeKitchenId;
  final int idSequence;
  final UserAccount? currentUser;

  Map<String, dynamic> toJson() => {
        'requests': requests.map((r) => r.toJson()).toList(),
        'kitchens': kitchens.map((k) => k.toJson()).toList(),
        'notifications': notifications.map((n) => n.toJson()).toList(),
        'events': events.map((e) => e.toJson()).toList(),
        'activeKitchenId': activeKitchenId,
        'idSequence': idSequence,
        'currentUser': currentUser?.toJson(),
      };

  factory MealPrepSnapshot.fromJson(Map<String, dynamic> json) {
    final rawUser = json['currentUser'] as Map<String, dynamic>?;
    final rawEvents = (json['events'] as List<dynamic>?) ?? const [];
    return MealPrepSnapshot(
      requests: (json['requests'] as List<dynamic>)
          .map((e) => MealRequest.fromJson(e as Map<String, dynamic>))
          .toList(),
      kitchens: (json['kitchens'] as List<dynamic>)
          .map((e) => CloudKitchen.fromJson(e as Map<String, dynamic>))
          .toList(),
      notifications: (json['notifications'] as List<dynamic>)
          .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
          .toList(),
      events: rawEvents
          .map((e) => AnalyticsEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      activeKitchenId: json['activeKitchenId'] as String,
      idSequence: (json['idSequence'] as int?) ?? 100,
      currentUser: rawUser != null ? UserAccount.fromJson(rawUser) : null,
    );
  }
}

/// Pluggable persistence & backend seam.
///
/// Uses [SharedPreferencesMealPrepRepository] locally by default; swap in a
/// Firebase Firestore or Supabase adapter implementing these 3 methods to go
/// multi-user cloud-synced without touching any UI screens.
abstract class MealPrepRepository {
  Future<MealPrepSnapshot?> loadSnapshot();
  Future<void> saveSnapshot(MealPrepSnapshot snapshot);
  Future<void> clearSnapshot();
}

class SharedPreferencesMealPrepRepository implements MealPrepRepository {
  const SharedPreferencesMealPrepRepository();

  static const String _storageKey = 'macro_prep_state_v4';

  @override
  Future<MealPrepSnapshot?> loadSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return MealPrepSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveSnapshot(MealPrepSnapshot snapshot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(snapshot.toJson()));
    } catch (_) {
      // Gracefully ignore storage errors in restricted environments.
    }
  }

  @override
  Future<void> clearSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}

class InMemoryMealPrepRepository implements MealPrepRepository {
  MealPrepSnapshot? _snapshot;

  @override
  Future<MealPrepSnapshot?> loadSnapshot() async => _snapshot;

  @override
  Future<void> saveSnapshot(MealPrepSnapshot snapshot) async {
    _snapshot = snapshot;
  }

  @override
  Future<void> clearSnapshot() async {
    _snapshot = null;
  }
}
