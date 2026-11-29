import 'package:material_ui/material_ui.dart';

import '../config/cloud_config.dart';
import '../state/meal_prep_store.dart';
import '../theme/app_theme.dart';

/// Phase 1 Live Multi-Device Supabase Sync configuration sheet.
///
/// Allows connecting Customer and Kitchen devices to the same Supabase project
/// so new routed orders, 3-round / 5-min negotiations, and AED payments sync
/// live across separate iPhones/tablets.
Future<void> showCloudSyncSheet(BuildContext context) async {
  final store = MealPrepScope.read(context);
  final current = store.cloudConfig;
  var provider = current.provider;
  final urlCtrl = TextEditingController(text: current.endpointUrl);
  final keyCtrl = TextEditingController(text: current.backendApiKey);
  bool isTesting = false;
  String? testResultMessage;
  bool? testResultOk;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setModalState) {
        final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;

        Future<void> saveAndMaybeTest({required bool runTest}) async {
          final updated = current.copyWith(
            provider: provider,
            endpointUrl: urlCtrl.text.trim(),
            backendApiKey: keyCtrl.text.trim(),
          );
          await store.updateCloudConfig(updated);
          if (!runTest) {
            if (sheetContext.mounted) Navigator.of(sheetContext).pop();
            return;
          }
          setModalState(() {
            isTesting = true;
            testResultMessage = null;
          });
          final (ok, msg) = await store.testCloudConnection();
          if (ok) {
            await store.syncNow();
          }
          if (!sheetContext.mounted) return;
          setModalState(() {
            isTesting = false;
            testResultOk = ok;
            testResultMessage = msg;
          });
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(18, 12, 18, bottomInset + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Icon(Icons.cloud_sync_rounded, color: AppColors.primary),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Phase 1: Live Multi-Device Sync',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Status: ${store.cloudSyncStatus}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<CloudBackendProvider>(
                  initialValue: provider,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Sync Backend',
                    prefixIcon: Icon(Icons.storage_rounded, size: 19),
                  ),
                  items: CloudBackendProvider.values
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(p.label, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => provider = v);
                  },
                ),
                if (provider != CloudBackendProvider.localOnly) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    decoration: InputDecoration(
                      labelText: provider == CloudBackendProvider.supabaseRest
                          ? 'Supabase Project URL'
                          : 'Firebase Project ID',
                      hintText: provider == CloudBackendProvider.supabaseRest
                          ? 'https://your-project.supabase.co'
                          : 'macroprep-prod',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: keyCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: provider == CloudBackendProvider.supabaseRest
                          ? 'Supabase Anon Public Key'
                          : 'Firebase Web API Key',
                      hintText: 'eyJhbGciOi...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Run backend/supabase_schema.sql once in your Supabase SQL Editor, then paste your URL & Anon Key on both Customer and Kitchen devices.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
                if (testResultMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (testResultOk ?? false)
                          ? AppColors.acceptedBg
                          : AppColors.declinedBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          (testResultOk ?? false)
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 18,
                          color: (testResultOk ?? false)
                              ? AppColors.accepted
                              : AppColors.declined,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            testResultMessage!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: (testResultOk ?? false)
                                  ? AppColors.accepted
                                  : AppColors.declined,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (provider != CloudBackendProvider.localOnly) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isTesting
                              ? null
                              : () => saveAndMaybeTest(runTest: true),
                          icon: isTesting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.wifi_tethering_rounded,
                                  size: 17),
                          label: const Text('Test Live'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: isTesting
                            ? null
                            : () => saveAndMaybeTest(runTest: false),
                        child: Text(
                          provider == CloudBackendProvider.localOnly
                              ? 'Use Local Mode'
                              : 'Save & Sync',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  urlCtrl.dispose();
  keyCtrl.dispose();
}
