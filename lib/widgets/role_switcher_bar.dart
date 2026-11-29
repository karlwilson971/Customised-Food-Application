import 'package:material_ui/material_ui.dart';

import '../state/meal_prep_store.dart';
import '../theme/app_theme.dart';

/// Compact mobile segmented control to toggle between User, Kitchen, and AI Ops workspaces.
class RoleSwitcherBar extends StatelessWidget {
  const RoleSwitcherBar({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final opsAlerts = store.opsReport.attentionCount;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _RoleOption(
            label: 'User',
            selected: store.role == AppRole.customer,
            onTap: () => store.setRole(AppRole.customer),
          ),
          _RoleOption(
            label: 'Kitchen',
            selected: store.role == AppRole.cloudKitchen,
            badgeCount: store.pendingCount,
            badgeColor: AppColors.secondary,
            onTap: () => store.setRole(AppRole.cloudKitchen),
          ),
          _RoleOption(
            label: 'AI Ops',
            selected: store.role == AppRole.operations,
            badgeCount: opsAlerts,
            badgeColor: AppColors.declined,
            onTap: () => store.setRole(AppRole.operations),
          ),
        ],
      ),
    );
  }
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.badgeColor = AppColors.secondary,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
            ),
            if (badgeCount > 0 && !selected) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
