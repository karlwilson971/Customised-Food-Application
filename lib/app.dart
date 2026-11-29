import 'package:material_ui/material_ui.dart';

import 'screens/auth/auth_screen.dart';
import 'screens/customer/customer_home_screen.dart';
import 'screens/kitchen/kitchen_dashboard_screen.dart';
import 'screens/ops/ops_agent_dashboard_screen.dart';
import 'state/meal_prep_store.dart';
import 'theme/app_theme.dart';
import 'widgets/mobile_only_guard.dart';

class MacroPrepApp extends StatefulWidget {
  const MacroPrepApp({
    super.key,
    this.store,
    this.bypassMobileGuardForTest = false,
    this.enableHydration = true,
  });

  final MealPrepStore? store;
  final bool bypassMobileGuardForTest;
  final bool enableHydration;

  @override
  State<MacroPrepApp> createState() => _MacroPrepAppState();
}

class _MacroPrepAppState extends State<MacroPrepApp> {
  late final MealPrepStore _store;
  late final bool _ownsStore;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.store == null;
    _store = widget.store ?? MealPrepStore(autoSignInDemo: false);
    if (widget.enableHydration) {
      _store.hydrate();
    }
  }

  @override
  void dispose() {
    if (_ownsStore) {
      _store.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MealPrepScope(
      store: _store,
      child: MaterialApp(
        title: 'MacroPrep',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: MobileOnlyGuard(
          bypassForTesting: widget.bypassMobileGuardForTest,
          child: const _RoleRouterShell(),
        ),
      ),
    );
  }
}

class _RoleRouterShell extends StatelessWidget {
  const _RoleRouterShell();

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final Widget screen;
    if (!store.isAuthenticated) {
      screen = const AuthScreen(key: ValueKey('auth_shell'));
    } else if (store.role == AppRole.customer) {
      screen = const CustomerHomeScreen(key: ValueKey('customer_shell'));
    } else if (store.role == AppRole.cloudKitchen) {
      screen = const KitchenDashboardScreen(key: ValueKey('kitchen_shell'));
    } else {
      screen = const OpsAgentDashboardScreen(key: ValueKey('ops_shell'));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: screen,
    );
  }
}
