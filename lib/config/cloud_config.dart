import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CloudBackendProvider {
  localOnly('Local Device Only'),
  supabaseRest('Supabase (Postgres REST)'),
  firebaseFirestoreRest('Firebase Firestore REST');

  const CloudBackendProvider(this.label);

  final String label;
}

/// Phase 2 runtime configuration for Cloud Backend Sync & Gemini API Agents.
///
/// Supports compile-time `--dart-define` values OR live configuration inside
/// the AI Ops Command Center (persisted locally via SharedPreferences).
@immutable
class CloudRuntimeConfig {
  const CloudRuntimeConfig({
    this.provider = CloudBackendProvider.localOnly,
    this.endpointUrl = '',
    this.backendApiKey = '',
    this.geminiApiKey = '',
    this.geminiModel = 'gemini-2.5-flash',
  });

  static const String _prefsKey = 'macro_prep_cloud_config_v1';

  final CloudBackendProvider provider;

  /// Supabase project URL (e.g. `https://xyz.supabase.co`) or Firebase Project ID.
  final String endpointUrl;
  final String backendApiKey;
  final String geminiApiKey;
  final String geminiModel;

  bool get hasGeminiKey => geminiApiKey.trim().isNotEmpty;

  bool get isCloudBackendEnabled =>
      provider != CloudBackendProvider.localOnly &&
      endpointUrl.trim().isNotEmpty;

  factory CloudRuntimeConfig.fromEnvironment() {
    const geminiKey = String.fromEnvironment('GEMINI_API_KEY');
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const firebaseProject = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const firebaseKey = String.fromEnvironment('FIREBASE_API_KEY');

    if (supabaseUrl.isNotEmpty) {
      return const CloudRuntimeConfig(
        provider: CloudBackendProvider.supabaseRest,
        endpointUrl: supabaseUrl,
        backendApiKey: supabaseKey,
        geminiApiKey: geminiKey,
      );
    }
    if (firebaseProject.isNotEmpty) {
      return const CloudRuntimeConfig(
        provider: CloudBackendProvider.firebaseFirestoreRest,
        endpointUrl: firebaseProject,
        backendApiKey: firebaseKey,
        geminiApiKey: geminiKey,
      );
    }
    return const CloudRuntimeConfig(geminiApiKey: geminiKey);
  }

  CloudRuntimeConfig copyWith({
    CloudBackendProvider? provider,
    String? endpointUrl,
    String? backendApiKey,
    String? geminiApiKey,
    String? geminiModel,
  }) {
    return CloudRuntimeConfig(
      provider: provider ?? this.provider,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      backendApiKey: backendApiKey ?? this.backendApiKey,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      geminiModel: geminiModel ?? this.geminiModel,
    );
  }

  Map<String, dynamic> toJson() => {
        'provider': provider.name,
        'endpointUrl': endpointUrl,
        'backendApiKey': backendApiKey,
        'geminiApiKey': geminiApiKey,
        'geminiModel': geminiModel,
      };

  factory CloudRuntimeConfig.fromJson(Map<String, dynamic> json) {
    return CloudRuntimeConfig(
      provider: CloudBackendProvider.values.firstWhere(
        (p) => p.name == json['provider'],
        orElse: () => CloudBackendProvider.localOnly,
      ),
      endpointUrl: (json['endpointUrl'] as String?) ?? '',
      backendApiKey: (json['backendApiKey'] as String?) ?? '',
      geminiApiKey: (json['geminiApiKey'] as String?) ?? '',
      geminiModel: (json['geminiModel'] as String?) ?? 'gemini-2.5-flash',
    );
  }

  static Future<CloudRuntimeConfig> loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        return CloudRuntimeConfig.fromEnvironment();
      }
      return CloudRuntimeConfig.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return CloudRuntimeConfig.fromEnvironment();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(toJson()));
    } catch (_) {
      // Ignore storage errors in restricted test sandboxes.
    }
  }
}
