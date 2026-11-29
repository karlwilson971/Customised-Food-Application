import 'package:material_ui/material_ui.dart';

import '../../models/meal_request.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/fulfillment_stepper.dart';
import '../../widgets/macro_summary_card.dart';
import '../../widgets/meal_group_card.dart';
import '../../widgets/negotiation_timer_banner.dart';
import '../../widgets/status_badge.dart';
import 'kitchen_decision_sheets.dart';

/// Detailed Cloud Kitchen review & fulfillment screen where operators inspect
/// foods, macros, allergies, stock availability, send quotes or counter-offers,
/// decline requests, or advance confirmed orders through the prep pipeline.
class KitchenReviewScreen extends StatelessWidget {
  const KitchenReviewScreen({super.key, required this.requestId});

  final String requestId;

  Future<void> _handleQuote(BuildContext context, MealRequest request) async {
    final input = await showAcceptRequestSheet(context, request: request);
    if (input == null || !context.mounted) return;
    MealPrepScope.read(context).submitKitchenQuote(
      requestId: request.id,
      quotedPrice: input.quotedPrice,
      estimatedPrepMinutes: input.estimatedPrepMinutes,
      kitchenNote: input.kitchenNote,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent quote (${AppFormatters.currency(input.quotedPrice)}) for "${request.title}"',
        ),
      ),
    );
  }

  Future<void> _handleCounterOffer(
    BuildContext context,
    MealRequest request,
  ) async {
    final input = await showCounterOfferSheet(context, request: request);
    if (input == null || !context.mounted) return;
    MealPrepScope.read(context).submitKitchenCounterOffer(
      requestId: request.id,
      proposedMeals: input.proposedMeals,
      quotedPrice: input.quotedPrice,
      estimatedPrepMinutes: input.estimatedPrepMinutes,
      kitchenNote: input.kitchenNote,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sent counter-offer (${AppFormatters.currency(input.quotedPrice)}) to ${request.customerName}',
        ),
      ),
    );
  }

  Future<void> _handleDecline(BuildContext context, MealRequest request) async {
    final input = await showDeclineRequestSheet(context, request: request);
    if (input == null || !context.mounted) return;
    MealPrepScope.read(context).declineRequest(
      requestId: request.id,
      reason: input.reason,
      kitchenNote: input.kitchenNote,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Declined "${request.title}"')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final request = store.findById(requestId);
    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Review Request')),
        body: const Center(child: Text('Meal request not found.')),
      );
    }

    final kitchen = store.activeKitchen;
    final myOffer = request.offerFromKitchen(kitchen.id);
    final canRespond = request.status.isAwaitingDecision;
    final isMyConfirmedOrder =
        request.acceptedOffer?.kitchenId == kitchen.id &&
            request.status.isActiveFulfillment;
    final nextStage = request.status.nextFulfillmentStep;
    final showBoxLabel = request.status == MealRequestStatus.packed ||
        request.status == MealRequestStatus.outForDelivery ||
        request.status == MealRequestStatus.delivered;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kitchen Order Review'),
        actions: [
          if (request.status == MealRequestStatus.declined)
            TextButton(
              onPressed: () {
                store.reopenForReview(request.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Request moved back to Pending Review.'),
                  ),
                );
              },
              child: const Text('Reopen'),
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          (canRespond || (isMyConfirmedOrder && nextStage != null)) ? 104 : 32,
        ),
        children: [
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusBadge(status: request.status),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppFormatters.relativeTime(request.createdAt),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  request.title,
                  style: const TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                _InfoRow(
                  icon: Icons.person_outline_rounded,
                  label: 'Customer',
                  value: request.customerName,
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  icon: Icons.inventory_2_outlined,
                  label: 'Batch Size',
                  value:
                      '${request.mealCount} boxes (${AppFormatters.batchWeight(request.perMealWeightGrams, request.mealCount)} total)',
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  icon: Icons.event_outlined,
                  label: 'Delivery',
                  value:
                      '${AppFormatters.shortDate(request.deliveryDate)} • ${request.deliveryWindow}',
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  icon: Icons.location_on_outlined,
                  label: 'Drop-off',
                  value: request.deliveryAddress,
                ),
              ],
            ),
          ),

          if (request.status.isAwaitingDecision) ...[
            const SizedBox(height: 12),
            NegotiationTimerBanner(
              request: request,
              viewerRole: AppRole.cloudKitchen,
            ),
          ],

          if (request.negotiationHistory.isNotEmpty) ...[
            const SizedBox(height: 12),
            NegotiationHistoryCard(history: request.negotiationHistory),
          ],

          if (request.status.isActiveFulfillment ||
              request.status == MealRequestStatus.delivered) ...[
            const SizedBox(height: 14),
            FulfillmentTrackerCard(request: request),
            if (showBoxLabel) ...[
              const SizedBox(height: 14),
              MacroBoxLabelCard(request: request),
            ],
          ],

          if (request.hasAllergies || request.dietaryTags.isNotEmpty) ...[
            const SizedBox(height: 14),
            SurfaceCard(
              backgroundColor: request.hasAllergies
                  ? AppColors.pendingBg.withAlpha(135)
                  : AppColors.surface,
              borderColor: request.hasAllergies
                  ? AppColors.pending.withAlpha(140)
                  : AppColors.border,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        request.hasAllergies
                            ? Icons.warning_amber_rounded
                            : Icons.verified_user_outlined,
                        color: request.hasAllergies
                            ? AppColors.pending
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          request.hasAllergies
                              ? 'ALLERGY & DIETARY CHECK'
                              : 'Dietary Requirements',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: request.hasAllergies
                                ? AppColors.pending
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (request.hasAllergies) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Declared allergies: ${request.allergies}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                  if (request.dietaryTags.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: request.dietaryTags
                          .map(
                            (tag) => Chip(
                              label: Text(
                                tag.label,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          MacroSummaryCard(
            macros: request.perMealMacros,
            targetMacros: request.targetMacros,
            title: 'Macro Verification (Per Box)',
            subtitle: request.targetMacros != null
                ? (request.isWithinMacroTarget
                    ? 'Food list aligns within ±10% of customer calorie target'
                    : 'Heads-up: Food list differs >10% from customer target')
                : 'No target override — weigh exact requested portions',
          ),

          const SizedBox(height: 16),
          Text(
            'Prep Sheet (${request.distinctMealCount} meal${request.distinctMealCount == 1 ? '' : 's'} • ${request.mealCount} total boxes)',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < request.meals.length; i++) ...[
            MealGroupCard(meal: request.meals[i], mealNumber: i + 1),
            const SizedBox(height: 12),
          ],

          if (request.prepInstructions.isNotEmpty) ...[
            const SizedBox(height: 4),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Customer Prep Instructions',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    request.prepInstructions,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (myOffer != null) ...[
            const SizedBox(height: 14),
            _MyOfferBanner(offer: myOffer),
          ],
        ],
      ),
      bottomNavigationBar: _buildBottomActionBar(
        context,
        store: store,
        request: request,
        canRespond: canRespond,
        isMyConfirmedOrder: isMyConfirmedOrder,
        nextStage: nextStage,
      ),
    );
  }

  Widget? _buildBottomActionBar(
    BuildContext context, {
    required MealPrepStore store,
    required MealRequest request,
    required bool canRespond,
    required bool isMyConfirmedOrder,
    required MealRequestStatus? nextStage,
  }) {
    if (canRespond) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _handleDecline(context, request),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.declined,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    side: BorderSide(color: AppColors.declined.withAlpha(130)),
                  ),
                  child: const Text('Decline', overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: request.canSendAnotherAlternative
                      ? () => _handleCounterOffer(context, request)
                      : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.secondary,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    side: BorderSide(color: AppColors.secondary.withAlpha(140)),
                  ),
                  child: Text(
                    request.canSendAnotherAlternative
                        ? 'Alternative'
                        : 'Max (3/3)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () => _handleQuote(context, request),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accepted,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text(
                    'Accept / Quote',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (isMyConfirmedOrder && nextStage != null) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: FilledButton.icon(
            onPressed: () {
              store.advanceFulfillmentStatus(request.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Updated status to "${nextStage.label}"'),
                ),
              );
            },
            icon: const Icon(Icons.fast_forward_rounded, size: 18),
            label: Text('Advance Order → ${nextStage.label}'),
          ),
        ),
      );
    }

    return null;
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _MyOfferBanner extends StatelessWidget {
  const _MyOfferBanner({required this.offer});

  final KitchenOffer offer;

  @override
  Widget build(BuildContext context) {
    final isDecline = offer.type == KitchenOfferType.decline;
    final fg = isDecline ? AppColors.declined : AppColors.accepted;
    final bg = isDecline ? AppColors.declinedBg : AppColors.acceptedBg;

    return SurfaceCard(
      backgroundColor: bg.withAlpha(100),
      borderColor: fg.withAlpha(90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Kitchen Response (${offer.type.label})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          const SizedBox(height: 6),
          if (!isDecline)
            Text(
              'Quote: ${AppFormatters.currency(offer.quotedPrice ?? 0)}  •  Prep ETA: ${offer.estimatedPrepMinutes ?? 0} mins',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            )
          else if (offer.declineReason != null)
            Text(
              'Reason: ${offer.declineReason}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          if (offer.kitchenNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: ${offer.kitchenNote}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
