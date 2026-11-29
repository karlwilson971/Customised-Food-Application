import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/cloud_config.dart';
import 'meal_prep_repository.dart';

/// Phase 2 offline-first Cloud Sync repository.
///
/// Persists immediately to local [SharedPreferencesMealPrepRepository], and when
/// configured with Supabase PostgREST or Firebase Firestore REST credentials,
/// syncs snapshots in the background with automatic graceful fallback.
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
  String _lastSyncStatus = 'Local persistence active';

  CloudRuntimeConfig get config => _config;
  String get lastSyncStatus => _lastSyncStatus;

  void updateConfig(CloudRuntimeConfig newConfig) {
    _config = newConfig;
    _lastSyncStatus = newConfig.isCloudBackendEnabled
        ? 'Configured for ${newConfig.provider.label}'
        : 'Local persistence active';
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

  Future<MealPrepSnapshot?> _loadRemote() async {
    try {
      if (_config.provider == CloudBackendProvider.supabaseRest) {
        final base = _config.endpointUrl.trim().replaceAll(RegExp(r'/$'), '');
        final uri = Uri.parse(
          '$base/rest/v1/macroprep_snapshots?id=eq.primary&select=payload',
        );
        final res = await _http.get(
          uri,
          headers: {
            'apikey': _config.backendApiKey.trim(),
            'Authorization': 'Bearer ${_config.backendApiKey.trim()}',
          },
        ).timeout(const Duration(seconds: 6));

        if (res.statusCode == 200) {
          final rows = jsonDecode(res.body) as List<dynamic>;
          if (rows.isNotEmpty) {
            final payload =
                (rows.first as Map<String, dynamic>)['payload']
                    as Map<String, dynamic>;
            _lastSyncStatus = 'Synced from Supabase';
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
      final payload = snapshot.toJson();
      if (_config.provider == CloudBackendProvider.supabaseRest) {
        final base = _config.endpointUrl.trim().replaceAll(RegExp(r'/$'), '');
        final uri = Uri.parse('$base/rest/v1/macroprep_snapshots');
        final res = await _http
            .post(
              uri,
              headers: {
                'apikey': _config.backendApiKey.trim(),
                'Authorization': 'Bearer ${_config.backendApiKey.trim()}',
                'Content-Type': 'application/json',
                'Prefer': 'resolution=merge-duplicates',
              },
              body: jsonEncode({
                'id': 'primary',
                'updated_at': DateTime.now().toIso8601String(),
                'payload': payload,
              }),
            )
            .timeout(const Duration(seconds: 6));

        _lastSyncStatus = (res.statusCode >= 200 && res.statusCode < 300)
            ? 'Synced to Supabase'
            : 'Supabase HTTP ${res.statusCode} (local copy safe)';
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
                  'updatedAt': {
                    'stringValue': DateTime.now().toIso8601String(),
                  },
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
}
