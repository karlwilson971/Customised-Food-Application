import 'package:material_ui/material_ui.dart';

import '../models/meal_request.dart';
import '../theme/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final MealRequestStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData icon) = switch (status) {
      MealRequestStatus.pending => (
          AppColors.pending,
          AppColors.pendingBg,
          Icons.schedule_rounded,
        ),
      MealRequestStatus.offersReceived => (
          AppColors.protein,
          const Color(0xFFDBEAFE),
          Icons.local_offer_rounded,
        ),
      MealRequestStatus.accepted => (
          AppColors.accepted,
          AppColors.acceptedBg,
          Icons.verified_rounded,
        ),
      MealRequestStatus.prepping => (
          const Color(0xFF7C3AED),
          const Color(0xFFEDE9FE),
          Icons.soup_kitchen_rounded,
        ),
      MealRequestStatus.packed => (
          AppColors.primary,
          const Color(0xFFCCFBF1),
          Icons.inventory_2_rounded,
        ),
      MealRequestStatus.outForDelivery => (
          const Color(0xFF0369A1),
          const Color(0xFFE0F2FE),
          Icons.delivery_dining_rounded,
        ),
      MealRequestStatus.delivered => (
          AppColors.accepted,
          AppColors.acceptedBg,
          Icons.check_circle_rounded,
        ),
      MealRequestStatus.declined => (
          AppColors.declined,
          AppColors.declinedBg,
          Icons.cancel_rounded,
        ),
      MealRequestStatus.expired => (
          const Color(0xFF475569),
          const Color(0xFFE2E8F0),
          Icons.timer_off_rounded,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 13 : 15, color: fg),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              color: fg,
              fontSize: compact ? 11.5 : 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
