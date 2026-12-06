import 'package:material_ui/material_ui.dart';

import '../../models/meal_request.dart';
import '../../services/offer_pricing_service.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/fulfillment_stepper.dart';
import '../../widgets/macro_summary_card.dart';
import '../../widgets/meal_group_card.dart';
import '../../widgets/negotiation_timer_banner.dart';
import '../../widgets/status_badge.dart';
import 'checkout_sheet.dart';
import 'create_meal_request_screen.dart';
import 'customer_reply_sheet.dart';

/// Detailed view of a customer's meal request, competing kitchen offers/counter-offers,
/// checkout confirmation, fulfillment tracker, macro box label, and 1-tap reorder.
class CustomerRequestDetailScreen extends StatelessWidget {
  const CustomerRequestDetailScreen({super.key, required this.requestId});

  final String requestId;

  Future<void> _confirmCancel(BuildContext context, MealRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Meal Request?'),
        content: Text(
          'Remove "${request.title}" from the cloud kitchen review queue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.declined),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      MealPrepScope.read(context).cancelPendingRequest(request.id);
      Navigator.of(context).pop();
    }
  }

  Future<void> _openEditor(BuildContext context, MealRequest request) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateMealRequestScreen(existingRequest: request),
      ),
    );
  }

  Future<void> _acceptOfferWithCheckout(
    BuildContext context,
    MealRequest request,
    KitchenOffer offer,
  ) async {
    final receipt = await showCheckoutSheet(
      context,
      request: request,
      offer: offer,
    );
    if (receipt == null || !context.mounted) return;
    MealPrepScope.read(context).confirmOfferAndPay(
      requestId: request.id,
      offerId: offer.id,
      receipt: receipt,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Paid ${AppFormatters.currency(receipt.totalPaid)}! ${offer.kitchenName} has been notified to start prep.',
        ),
      ),
    );
  }

  Future<void> _replyWithAlternative(
    BuildContext context,
    MealRequest request,
  ) async {
    final input = await showCustomerAlternativeSheet(
      context,
      request: request,
    );
    if (input == null || !context.mounted) return;
    final ok = MealPrepScope.read(context).submitCustomerAlternative(
      requestId: request.id,
      message: input.message,
      proposedMeals: input.proposedMeals,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Alternative sent! Restaurant now has 5:00 to respond.'
              : 'Unable to send alternative (3-exchange limit or timer expired).',
        ),
      ),
    );
  }

  void _reorder(BuildContext context, MealRequest request) {
    final created = MealPrepScope.read(context).reorderRequest(request.id);
    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reordered "${created.title}" for tomorrow!'),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final request = store.findById(requestId);
    if (request == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Request Details')),
        body: const Center(child: Text('This request is no longer available.')),
      );
    }

    final showBoxLabel = request.status == MealRequestStatus.packed ||
        request.status == MealRequestStatus.outForDelivery ||
        request.status == MealRequestStatus.delivered;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meal Request'),
        actions: [
          IconButton(
            onPressed: () => store.toggleFavorite(request.id),
            icon: Icon(
              request.isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: request.isFavorite ? AppColors.declined : null,
            ),
            tooltip: request.isFavorite
                ? 'Remove from favorites'
                : 'Save to favorites',
          ),
          if (request.status.isAwaitingDecision)
            IconButton(
              onPressed: () => _openEditor(context, request),
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit request',
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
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
                        'Submitted ${AppFormatters.relativeTime(request.createdAt)}',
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
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                _MetaLine(
                  icon: Icons.inventory_2_outlined,
                  text:
                      '${request.distinctMealCount} distinct meal${request.distinctMealCount == 1 ? '' : 's'} • ${request.mealCount} total box${request.mealCount == 1 ? '' : 'es'} • ${request.recurrence.label}',
                ),
                const SizedBox(height: 6),
                _MetaLine(
                  icon: Icons.event_outlined,
                  text:
                      '${AppFormatters.shortDate(request.deliveryDate)} • ${request.deliveryWindow}',
                ),
                const SizedBox(height: 6),
                _MetaLine(
                  icon: Icons.location_on_outlined,
                  text: request.deliveryZone.isNotEmpty
                      ? '${request.deliveryZone} • ${request.deliveryAddress}'
                      : request.deliveryAddress,
                ),
                if (request.routingSummary.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _MetaLine(
                    icon: Icons.hub_rounded,
                    text: request.routingSummary,
                  ),
                ],
              ],
            ),
          ),

          // Live 5-minute negotiation countdown + 3-exchange tracker
          if (request.status.isAwaitingDecision) ...[
            const SizedBox(height: 12),
            NegotiationTimerBanner(
              request: request,
              viewerRole: AppRole.customer,
            ),
          ],

          if (request.status == MealRequestStatus.expired) ...[
            const SizedBox(height: 12),
            const SurfaceCard(
              backgroundColor: Color(0xFFF1F5F9),
              borderColor: AppColors.textMuted,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.timer_off_rounded, color: AppColors.textSecondary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Order Closed — 5-Minute Response Timer Expired',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Neither side confirmed within the 5-minute turn window, so the order closed automatically. You can start a fresh request with 1 tap below.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],

          if (request.negotiationHistory.isNotEmpty) ...[
            const SizedBox(height: 12),
            NegotiationHistoryCard(history: request.negotiationHistory),
          ],

          // Competing Kitchen Offers & Counter-Offers
          if (request.status == MealRequestStatus.offersReceived &&
              request.activeQuotes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Kitchen Offers (${request.activeQuotes.length})',
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Accept an offer to checkout, or reply with an alternative (max 3 exchanges total).',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            for (final offer in request.activeQuotes) ...[
              _KitchenOfferCard(
                request: request,
                offer: offer,
                onAccept: () =>
                    _acceptOfferWithCheckout(context, request, offer),
              ),
              const SizedBox(height: 10),
            ],
            if (request.canSendAnotherAlternative)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _replyWithAlternative(context, request),
                  icon: const Icon(Icons.reply_rounded, size: 18),
                  label: Text(
                    'Reply with Alternative (${request.remainingExchanges} of $kMaxNegotiationExchanges left)',
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.pendingBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Max 3 back-and-forth exchanges reached — please Accept an offer or Cancel the request.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.pending,
                  ),
                ),
              ),
          ],

          // Confirmed Order Fulfillment Progress & Receipt
          if (request.status.isActiveFulfillment ||
              request.status == MealRequestStatus.delivered) ...[
            const SizedBox(height: 14),
            FulfillmentTrackerCard(request: request),
            if (showBoxLabel) ...[
              const SizedBox(height: 14),
              MacroBoxLabelCard(request: request),
            ],
            if (request.paymentReceipt != null) ...[
              const SizedBox(height: 14),
              _ReceiptCard(
                receipt: request.paymentReceipt!,
                kitchenName: request.acceptedOffer?.kitchenName ?? '',
              ),
            ],
          ],

          // Declined Banner
          if (request.status == MealRequestStatus.declined &&
              request.primaryDecision != null) ...[
            const SizedBox(height: 14),
            _DeclinedBanner(
              offer: request.primaryDecision!,
              onRevise: () => _openEditor(context, request),
            ),
          ],

          const SizedBox(height: 14),
          MacroSummaryCard(
            macros: request.perMealMacros,
            targetMacros: request.targetMacros,
            title: 'Per-Meal Macro Breakdown',
            subtitle:
                'Full batch (${request.mealCount} meals): ${request.totalBatchMacros.calories.round()} kcal total',
          ),

          if (request.hasAllergies || request.dietaryTags.isNotEmpty) ...[
            const SizedBox(height: 14),
            SurfaceCard(
              borderColor: request.hasAllergies
                  ? AppColors.pending.withAlpha(110)
                  : AppColors.border,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dietary Profile & Allergies',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (request.hasAllergies) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.pendingBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: AppColors.pending,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Allergies: ${request.allergies}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.pending,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (request.dietaryTags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: request.dietaryTags
                          .map(
                            (tag) => Chip(
                              label: Text(
                                tag.label,
                                style: const TextStyle(fontSize: 12),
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

          const SizedBox(height: 16),
          Text(
            'Meals in This Plan (${request.distinctMealCount})',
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
                    'Preparation Instructions',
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
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _reorder(context, request),
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: const Text('1-Tap Reorder for Tomorrow'),
            ),
          ),
          if (request.status.isAwaitingDecision) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _confirmCancel(context, request),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.declined,
                  side: BorderSide(color: AppColors.declined.withAlpha(110)),
                ),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Cancel Request'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KitchenOfferCard extends StatelessWidget {
  const _KitchenOfferCard({
    required this.request,
    required this.offer,
    required this.onAccept,
  });

  final MealRequest request;
  final KitchenOffer offer;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final isCounter = offer.type == KitchenOfferType.counterOffer;
    final accent = isCounter ? AppColors.secondary : AppColors.primary;
    final coveredMeals = (isCounter &&
            offer.proposedMeals != null &&
            offer.proposedMeals!.isNotEmpty)
        ? offer.proposedMeals!
        : request.meals;
    final estimate = OfferPricingService.estimateMeals(coveredMeals);
    final quoted = offer.quotedPrice ?? 0;
    final perBox = request.mealCount > 0 ? quoted / request.mealCount : quoted;
    final isFairPrice = quoted <= estimate.maxFairTotal;
    final itemPreview = coveredMeals
        .expand((m) => m.items)
        .take(4)
        .map((i) => '${i.portionGrams.round()}g ${i.name}')
        .join(', ');

    return SurfaceCard(
      borderColor: accent.withAlpha(110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withAlpha(24),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isCounter ? 'Counter-Offer' : 'Exact Quote',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '★ ${offer.kitchenRating.toStringAsFixed(1)} • ${offer.estimatedPrepMinutes ?? 0}m prep',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.kitchenName,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'For ${request.distinctMealCount} meal${request.distinctMealCount == 1 ? '' : 's'} • ${request.mealCount} box${request.mealCount == 1 ? '' : 'es'} (${estimate.totalGrams.round()}g)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppFormatters.currency(quoted),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                  Text(
                    '${AppFormatters.currency(perBox)} / box',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color:
                          isFairPrice ? AppColors.accepted : AppColors.pending,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (itemPreview.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                '${isCounter ? 'Proposed' : 'Matched items'}: $itemPreview',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
              ),
            ),
          ],
          if (offer.kitchenNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '"${offer.kitchenNote}"',
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                fontStyle: FontStyle.italic,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (isCounter && offer.proposedPerMealMacros != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Proposed Adjusted Macros / Box',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  MacroPillStrip(macros: offer.proposedPerMealMacros!),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onAccept,
              style: FilledButton.styleFrom(backgroundColor: AppColors.accepted),
              icon: const Icon(Icons.shopping_bag_outlined, size: 18),
              label: Text(
                isCounter
                    ? 'Accept Counter-Offer & Checkout'
                    : 'Accept Quote & Checkout',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt, required this.kitchenName});

  final PaymentReceipt receipt;
  final String kitchenName;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      backgroundColor: AppColors.acceptedBg.withAlpha(80),
      borderColor: AppColors.accepted.withAlpha(90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded,
                  size: 18, color: AppColors.accepted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Paid to $kitchenName',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accepted,
                  ),
                ),
              ),
              Text(
                AppFormatters.currency(receipt.totalPaid),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${receipt.methodLabel} • Ref ${receipt.transactionId}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeclinedBanner extends StatelessWidget {
  const _DeclinedBanner({required this.offer, required this.onRevise});

  final KitchenOffer offer;
  final VoidCallback onRevise;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      backgroundColor: AppColors.declinedBg.withAlpha(110),
      borderColor: AppColors.declined.withAlpha(90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.declined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Declined by ${offer.kitchenName}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.declined,
                  ),
                ),
              ),
            ],
          ),
          if (offer.declineReason != null &&
              offer.declineReason!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Reason: ${offer.declineReason}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (offer.kitchenNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '"${offer.kitchenNote}"',
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                fontStyle: FontStyle.italic,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onRevise,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Revise & Resubmit Request'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
