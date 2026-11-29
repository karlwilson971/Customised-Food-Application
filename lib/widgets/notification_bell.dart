import 'package:material_ui/material_ui.dart';

import '../state/meal_prep_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// AppBar bell icon with live unread badge that opens the in-app Notification Center.
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({
    super.key,
    required this.onOpenRequest,
  });

  final void Function(String requestId) onOpenRequest;

  void _openSheet(BuildContext context) {
    final store = MealPrepScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NotificationCenterSheet(onOpenRequest: onOpenRequest),
    ).then((_) => store.markAllNotificationsRead());
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final unread = store.unreadNotificationCount;

    return IconButton(
      tooltip: 'Notifications',
      visualDensity: VisualDensity.compact,
      onPressed: () => _openSheet(context),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_none_rounded),
          if (unread > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.declined,
                  borderRadius: BorderRadius.circular(10),
                ),
                constraints: const BoxConstraints(minWidth: 16),
                child: Text(
                  unread > 9 ? '9+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotificationCenterSheet extends StatelessWidget {
  const _NotificationCenterSheet({required this.onOpenRequest});

  final void Function(String requestId) onOpenRequest;

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final items = store.notificationsForCurrentRole;

    return SafeArea(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (store.unreadNotificationCount > 0)
                    TextButton(
                      onPressed: store.markAllNotificationsRead,
                      child: const Text('Mark all read'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'You are all caught up!',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final n = items[index];
                      return SurfaceCard(
                        padding: const EdgeInsets.all(12),
                        backgroundColor: n.isRead
                            ? AppColors.surface
                            : AppColors.primary.withAlpha(16),
                        borderColor: n.isRead
                            ? AppColors.border
                            : AppColors.primary.withAlpha(80),
                        onTap: n.requestId != null
                            ? () {
                                Navigator.of(context).pop();
                                onOpenRequest(n.requestId!);
                              }
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n.title,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  AppFormatters.relativeTime(n.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              n.body,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
