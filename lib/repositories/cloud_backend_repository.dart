import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/cloud_config.dart';
import 'meal_prep_repository.dart';

/// Result returned when checking for newer remote cloud state.
class RemoteSyncPollResult {
  const RemoteSyncPollResult({
    this.snapshot,
    this.remoteUpdatedAt,
    required this.statusLabel,
  });

  final MealPrepSnapshot? snapshot;
  final String? remoteUpdatedAt;
  final String statusLabel;
}

/// Phase 1 / Phase 2 offline-first Real-Time Cloud Sync repository.
///
/// Persists immediately to local [SharedPreferencesMealPrepRepository], and when
/// configured with Supabase PostgREST or Firebase Firestore REST credentials:
/// - Pushes full snapshots AND normalized `meal_requests` + `partner_kitchens` rows
/// - Polls `updated_at` timestamps so separate Customer & Kitchen devices stay
///   synchronized live within seconds while keeping each device's local sign-in.
class CloudSyncMealPrepRepository implements MealPrepRepository {
  CloudSyncMealPrepRepository({
    MealPrepRepository? localFallback,
    http.Client? httpClient,
    CloudRuntimeConfig? config,
  })  : _local = localFallback ?? const SharedPreferencesMealPrepRepository(),
        _http = httpClient ?? http.Client(),
        _config = config ?? CloudRuntimeConfig.fromEnvironment();

  final MealPrepRepository _local;
  final http.Client _http;
  CloudRuntimeConfig _config;
  String _lastSyncStatus = 'Local device mode';
  String? _lastKnownRemoteUpdatedAt;
  DateTime? _lastSyncedAt;

  CloudRuntimeConfig get config => _config;
  String get lastSyncStatus => _lastSyncStatus;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  void updateConfig(CloudRuntimeConfig newConfig) {
    _config = newConfig;
    _lastKnownRemoteUpdatedAt = null;
    _lastSyncStatus = newConfig.isCloudBackendEnabled
        ? 'Connected to ${newConfig.provider.label}'
        : 'Local device mode';
  }

  /// Verifies live connectivity & permissions against the configured cloud backend.
  Future<(bool ok, String message)> testConnection() async {
    if (!_config.isCloudBackendEnabled) {
      return (false, 'Select Supabase or Firebase and enter your project URL first.');
    }
    try {
      if (_config.provider == CloudBackendProvider.supabaseRest) {
        final base = _config.endpointUrl.trim().replaceAll(RegExp(r'/$'), '');
        final uri = Uri.parse(
          '$base/rest/v1/macroprep_snapshots?select=id,updated_at&limit=1',
        );
        final res = await _http.get(uri, headers: _supabaseHeaders()).timeout(
              const Duration(seconds: 6),
            );
        if (res.statusCode == 200) {
          _lastSyncStatus = 'Live Supabase sync verified';
          _lastSyncedAt = DateTime.now();
          return (true, 'Connected to Supabase! Real-time multi-device sync is active.');
        }
        return (
          false,
          'Supabase returned HTTP ${res.statusCode}. Check your URL, Anon Key, and run backend/supabase_schema.sql.',
        );
      } else if (_config.provider ==
          CloudBackendProvider.firebaseFirestoreRest) {
        final projectId = _config.endpointUrl.trim();
        final keyParam = _config.backendApiKey.trim().isNotEmpty
            ? '?key=${Uri.encodeQueryComponent(_config.backendApiKey.trim())}'
            : '';
        final uri = Uri.parse(
          'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents/macroprep/state$keyParam',
        );
        final res = await _http.get(uri).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200 || res.statusCode == 404) {
          _lastSyncStatus = 'Live Firestore sync verified';
          _lastSyncedAt = DateTime.now();
          return (true, 'Connected to Firebase Firestore!');
        }
        return (false, 'Firestore returned HTTP ${res.statusCode}.');
      }
    } catch (e) {
      return (false, 'Network error: $e');
    }
    return (false, 'Unsupported cloud provider.');
  }

  @override
  Future<MealPrepSnapshot?> loadSnapshot() async {
    if (_config.isCloudBackendEnabled) {
      final remote = await _loadRemote();
      if (remote != null) {
        await _local.saveSnapshot(remote);
        return remote;
      }
    }
    return _local.loadSnapshot();
  }

  /// Lightweight change-check for live Customer <-> Kitchen multi-device sync.
  ///
  /// Returns a non-null [RemoteSyncPollResult.snapshot] ONLY when another device
  /// has pushed a newer `updated_at` timestamp than this device last saw.
  Future<RemoteSyncPollResult> pollForRemoteChanges() async {
    if (!_config.isCloudBackendEnabled) {
      return const RemoteSyncPollResult(statusLabel: 'Local device mode');
    }
    try {
      if (_config.provider == CloudBackendProvider.supabaseRest) {
        final base = _config.endpointUrl.trim().replaceAll(RegExp(r'/$'), '');
        final metaUri = Uri.parse(
          '$base/rest/v1/macroprep_snapshots?id=eq.primary&select=updated_at',
        );
        final metaRes = await _http
            .get(metaUri, headers: _supabaseHeaders())
            .timeout(const Duration(seconds: 5));
        if (metaRes.statusCode != 200) {
          _lastSyncStatus = 'Supabase HTTP ${metaRes.statusCode}';
          return RemoteSyncPollResult(statusLabel: _lastSyncStatus);
        }
        final rows = jsonDecode(metaRes.body) as List<dynamic>;
        if (rows.isEmpty) {
          _lastSyncStatus = 'Supabase live • ready';
          return RemoteSyncPollResult(statusLabel: _lastSyncStatus);
        }
        final remoteUpdatedAt =
            (rows.first as Map<String, dynamic>)['updated_at'] as String?;
        if (remoteUpdatedAt == null ||
            remoteUpdatedAt == _lastKnownRemoteUpdatedAt) {
          _lastSyncStatus = 'Live Supabase sync active';
          _lastSyncedAt = DateTime.now();
          return RemoteSyncPollResult(
            remoteUpdatedAt: remoteUpdatedAt,
            statusLabel: _lastSyncStatus,
          );
        }
        // Remote changed on another device -> fetch full snapshot!
        final snapshot = await _loadRemote();
        if (snapshot != null) {
          _lastKnownRemoteUpdatedAt = remoteUpdatedAt;
          _lastSyncedAt = DateTime.now();
          await _local.saveSnapshot(snapshot);
          return RemoteSyncPollResult(
            snapshot: snapshot,
            remoteUpdatedAt: remoteUpdatedAt,
            statusLabel: 'Synced live update from Supabase',
          );
        }
      } else if (_config.provider ==
          CloudBackendProvider.firebaseFirestoreRest) {
        final snapshot = await _loadRemote();
        if (snapshot != null) {
          return RemoteSyncPollResult(
            snapshot: snapshot,
            statusLabel: 'Synced from Firestore',
          );
        }
      }
    } catch (_) {
      _lastSyncStatus = 'Offline — using local state';
    }
    return RemoteSyncPollResult(statusLabel: _lastSyncStatus);
  }

  @override
  Future<void> saveSnapshot(MealPrepSnapshot snapshot) async {
    await _local.saveSnapshot(snapshot);
    if (_config.isCloudBackendEnabled) {
      await _pushRemote(snapshot);
    }
  }

  @override
  Future<void> clearSnapshot() async {
    await _local.clearSnapshot();
  }

  Map<String, String> _supabaseHeaders({bool jsonBody = false}) => {
        'apikey': _config.backendApiKey.trim(),
        'Authorization': 'Bearer ${_config.backendApiKey.trim()}',
        if (jsonBody) 'Content-Type': 'application/json',
        if (jsonBody) 'Prefer': 'resolution=merge-duplicates',
      };

  Future<MealPrepSnapshot?> _loadRemote() async {
    try {
      if (_config.provider == CloudBackendProvider.supabaseRest) {
        final base = _config.endpointUrl.trim().replaceAll(RegExp(r'/$'), '');
        final uri = Uri.parse(
          '$base/rest/v1/macroprep_snapshots?id=eq.primary&select=updated_at,payload',
        );
        final res = await _http
            .get(uri, headers: _supabaseHeaders())
            .timeout(const Duration(seconds: 6));

        if (res.statusCode == 200) {
          final rows = jsonDecode(res.body) as List<dynamic>;
          if (rows.isNotEmpty) {
            final row = rows.first as Map<String, dynamic>;
            _lastKnownRemoteUpdatedAt = row['updated_at'] as String?;
            final payload = row['payload'] as Map<String, dynamic>;
            _lastSyncStatus = 'Synced from Supabase';
            _lastSyncedAt = DateTime.now();
            return MealPrepSnapshot.fromJson(payload);
          }
          _lastSyncStatus = 'Connected to Supabase (fresh workspace)';
        } else {
          _lastSyncStatus = 'Supabase HTTP ${res.statusCode} (using local)';
        }
      } else if (_config.provider ==
          CloudBackendProvider.firebaseFirestoreRest) {
        final projectId = _config.endpointUrl.trim();
        final keyParam = _config.backendApiKey.trim().isNotEmpty
            ? '?key=${Uri.encodeQueryComponent(_config.backendApiKey.trim())}'
            : '';
        final uri = Uri.parse(
          'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents/macroprep/state$keyParam',
        );
        final res = await _http.get(uri).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final doc = jsonDecode(res.body) as Map<String, dynamic>;
          final fields = doc['fields'] as Map<String, dynamic>?;
          final payloadStr =
              (fields?['payloadJson'] as Map<String, dynamic>?)?['stringValue']
                  as String?;
          if (payloadStr != null && payloadStr.isNotEmpty) {
            _lastSyncStatus = 'Synced from Firestore';
            _lastSyncedAt = DateTime.now();
            return MealPrepSnapshot.fromJson(
              jsonDecode(payloadStr) as Map<String, dynamic>,
            );
          }
        } else {
          _lastSyncStatus = 'Firestore HTTP ${res.statusCode} (using local)';
        }
      }
    } catch (_) {
      _lastSyncStatus = 'Cloud unreachable — saved locally';
    }
    return null;
  }

  Future<void> _pushRemote(MealPrepSnapshot snapshot) async {
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final payload = snapshot.toJson();
      if (_config.provider == CloudBackendProvider.supabaseRest) {
        final base = _config.endpointUrl.trim().replaceAll(RegExp(r'/$'), '');
        final uri = Uri.parse('$base/rest/v1/macroprep_snapshots');
        final res = await _http
            .post(
              uri,
              headers: _supabaseHeaders(jsonBody: true),
              body: jsonEncode({
                'id': 'primary',
                'updated_at': nowIso,
                'payload': payload,
              }),
            )
            .timeout(const Duration(seconds: 6));

        if (res.statusCode >= 200 && res.statusCode < 300) {
          _lastKnownRemoteUpdatedAt = nowIso;
          _lastSyncedAt = DateTime.now();
          _lastSyncStatus = 'Live Supabase sync active';
          // Best-effort sync of normalized meal_requests & partner_kitchens tables
          // for SQL reporting, Realtime filters, and Phase 2 WhatsApp webhooks.
          _pushNormalizedSupabaseTables(base, nowIso, snapshot);
        } else {
          _lastSyncStatus = 'Supabase HTTP ${res.statusCode} (local copy safe)';
        }
      } else if (_config.provider ==
          CloudBackendProvider.firebaseFirestoreRest) {
        final projectId = _config.endpointUrl.trim();
        final keyParam = _config.backendApiKey.trim().isNotEmpty
            ? '?key=${Uri.encodeQueryComponent(_config.backendApiKey.trim())}'
            : '';
        final uri = Uri.parse(
          'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents/macroprep/state$keyParam',
        );
        final res = await _http
            .patch(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'fields': {
                  'payloadJson': {'stringValue': jsonEncode(payload)},
                  'updatedAt': {'stringValue': nowIso},
                },
              }),
            )
            .timeout(const Duration(seconds: 6));

        _lastSyncStatus = (res.statusCode >= 200 && res.statusCode < 300)
            ? 'Synced to Firestore'
            : 'Firestore HTTP ${res.statusCode} (local copy safe)';
      }
    } catch (_) {
      _lastSyncStatus = 'Cloud offline — saved locally';
    }
  }

  /// Best-effort upsert into normalized `meal_requests` & `partner_kitchens` tables.
  void _pushNormalizedSupabaseTables(
    String base,
    String nowIso,
    MealPrepSnapshot snapshot,
  ) {
    final headers = _supabaseHeaders(jsonBody: true);
    if (snapshot.requests.isNotEmpty) {
      final requestRows = snapshot.requests
          .map(
            (r) => {
              'id': r.id,
              'title': r.title,
              'customer_name': r.customerName,
              'delivery_zone': r.deliveryZone,
              'status': r.status.name,
              'currency': 'AED',
              'meal_count': r.mealCount,
              'negotiation_round': r.negotiationRound,
              'awaiting_turn': r.awaitingTurn.name,
              'turn_expires_at': r.turnExpiresAt.toUtc().toIso8601String(),
              'routed_kitchen_ids': r.routedKitchenIds,
              'accepted_kitchen_id': r.acceptedOffer?.kitchenId,
              'total_paid_aed': r.paymentReceipt?.totalPaid,
              'updated_at': nowIso,
              'payload': r.toJson(),
            },
          )
          .toList();
      _http
          .post(
            Uri.parse('$base/rest/v1/meal_requests'),
            headers: headers,
            body: jsonEncode(requestRows),
          )
          .timeout(const Duration(seconds: 5))
          .catchError((_) => http.Response('', 500));
    }

    if (snapshot.kitchens.isNotEmpty) {
      final kitchenRows = snapshot.kitchens
          .map(
            (k) => {
              'id': k.id,
              'name': k.name,
              'neighborhood': k.neighborhood,
              'delivery_zones': k.deliveryZones,
              'certifications': k.certifications.map((c) => c.name).toList(),
              'is_accepting_orders': k.isAcceptingOrders,
              'daily_box_capacity': k.dailyBoxCapacity,
              'avg_response_minutes': k.avgResponseMinutes,
              'acceptance_rate': k.acceptanceRate,
              'updated_at': nowIso,
            },
          )
          .toList();
      _http
          .post(
            Uri.parse('$base/rest/v1/partner_kitchens'),
            headers: headers,
            body: jsonEncode(kitchenRows),
          )
          .timeout(const Duration(seconds: 5))
          .catchError((_) => http.Response('', 500));
    }
  }
}
