import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Enforces that MacroPrep runs exclusively on mobile platforms (iOS & Android).
///
/// In debug mode on non-mobile hosts, renders the app inside a 390×844 mobile
/// phone frame for interactive preview while keeping release builds mobile-only.
class MobileOnlyGuard extends StatelessWidget {
  const MobileOnlyGuard({
    super.key,
    required this.child,
    this.bypassForTesting = false,
  });

  final Widget child;
  final bool bypassForTesting;

  static bool get isSupportedMobilePlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  Widget build(BuildContext context) {
    if (bypassForTesting || isSupportedMobilePlatform) {
      return child;
    }

    if (!kReleaseMode) {
      return _MobilePreviewFrame(child: child);
    }

    return const Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: SurfaceCard(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.smartphone_rounded,
                    size: 56,
                    color: AppColors.primary,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Mobile Application Only',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'MacroPrep is designed exclusively for iOS and Android mobile devices. '
                    'Please launch this app on an iOS simulator, Android emulator, or mobile handset.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MobilePreviewFrame extends StatelessWidget {
  const _MobilePreviewFrame({required this.child});

  final Widget child;

  static const Size _phoneSize = Size(390, 844);

  @override
  Widget build(BuildContext context) {
    final parentMedia = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FittedBox(
              fit: BoxFit.contain,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.smartphone_rounded,
                          size: 14,
                          color: Color(0xFF2DD4BF),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'MacroPrep • Mobile Preview (390×844 • iOS / Android)',
                          style: TextStyle(
                            color: Color(0xFFE2E8F0),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF020617),
                      borderRadius: BorderRadius.circular(44),
                      border: Border.all(
                        color: const Color(0xFF334155),
                        width: 2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 32,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(34),
                      child: SizedBox(
                        width: _phoneSize.width,
                        height: _phoneSize.height,
                        child: MediaQuery(
                          data: parentMedia.copyWith(
                            size: _phoneSize,
                            padding: const EdgeInsets.only(top: 12, bottom: 16),
                            viewPadding:
                                const EdgeInsets.only(top: 12, bottom: 16),
                          ),
                          child: Navigator(
                            onGenerateRoute: (_) => MaterialPageRoute<void>(
                              builder: (_) => child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
