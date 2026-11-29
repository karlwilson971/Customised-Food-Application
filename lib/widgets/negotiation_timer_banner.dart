import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/meal_request.dart';
import '../state/meal_prep_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Live 5-minute per-turn countdown banner + 3-exchange progress indicator.
/// Automatically closes the order via [MealPrepStore.checkAndExpireTimedOutOrders]
/// when the 5-minute clock reaches 00:00.
class NegotiationTimerBanner extends StatefulWidget {
  const NegotiationTimerBanner({
    super.key,
    required this.request,
    required this.viewerRole,
  });

  final MealRequest request;
  final AppRole viewerRole;

  @override
  State<NegotiationTimerBanner> createState() => _NegotiationTimerBannerState();
}

class _NegotiationTimerBannerState extends State<NegotiationTimerBanner> {
  Timer? _ticker;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.request.remainingTurnTime();
    _startTickerIfNeeded();
  }

  @override
  void didUpdateWidget(covariant NegotiationTimerBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request.turnStartedAt != widget.request.turnStartedAt ||
        oldWidget.request.status != widget.request.status) {
      _remaining = widget.request.remainingTurnTime();
      _ticker?.cancel();
      _startTickerIfNeeded();
    }
  }

  void _startTickerIfNeeded() {
    if (!widget.request.status.isAwaitingDecision) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = widget.request.remainingTurnTime();
      if (next <= Duration.zero) {
        _ticker?.cancel();
        MealPrepScope.read(context).checkAndExpireTimedOutOrders();
      }
      setState(() => _remaining = next);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formatClock(Duration d) {
    final totalSecs = d.inSeconds.clamp(0, 3599);
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    if (!req.status.isAwaitingDecision) return const SizedBox.shrink();

    final isMyTurn = (widget.viewerRole == AppRole.customer &&
            req.awaitingTurn == NegotiationTurn.customer) ||
        (widget.viewerRole == AppRole.cloudKitchen &&
            req.awaitingTurn == NegotiationTurn.restaurant);

    final isUrgent = _remaining.inSeconds <= 60;
    final atFinalRound = !req.canSendAnotherAlternative;
    final Color accent = isUrgent
        ? AppColors.declined
        : (isMyTurn ? AppColors.primary : AppColors.secondary);
    final Color bg = isUrgent
        ? AppColors.declinedBg.withAlpha(130)
        : accent.withAlpha(20);

    final progress = (_remaining.inSeconds / kNegotiationTurnTimeout.inSeconds)
        .clamp(0.0, 1.0);

    return SurfaceCard(
      backgroundColor: bg,
      borderColor: accent.withAlpha(110),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 17, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isMyTurn
                      ? 'Your Turn to Respond'
                      : 'Waiting on ${req.awaitingTurn == NegotiationTurn.restaurant ? 'Restaurant' : 'Customer'}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _formatClock(_remaining),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: accent.withAlpha(40),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  atFinalRound
                      ? 'Max exchanges reached ($kMaxNegotiationExchanges/$kMaxNegotiationExchanges) — Accept or Close only'
                      : 'Back-and-forth: ${req.negotiationRound}/$kMaxNegotiationExchanges (${req.remainingExchanges} left)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Displays the back-and-forth alternative exchange log between Customer & Restaurant.
class NegotiationHistoryCard extends StatelessWidget {
  const NegotiationHistoryCard({super.key, required this.history});

  final List<NegotiationEntry> history;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) return const SizedBox.shrink();

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.swap_horiz_rounded,
                size: 17,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Alternative Exchanges (${history.length}/$kMaxNegotiationExchanges)',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < history.length; i++) ...[
            _ExchangeBubble(entry: history[i]),
            if (i < history.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _ExchangeBubble extends StatelessWidget {
  const _ExchangeBubble({required this.entry});

  final NegotiationEntry entry;

  @override
  Widget build(BuildContext context) {
    final isCustomer = entry.senderRole == AppRole.customer;
    final tint = isCustomer ? AppColors.primary : AppColors.secondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withAlpha(70)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Round ${entry.roundNumber} • ${entry.senderName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: tint,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                AppFormatters.relativeTime(entry.timestamp),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            entry.message,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: AppColors.textPrimary,
            ),
          ),
          if (entry.quotedPrice != null) ...[
            const SizedBox(height: 4),
            Text(
              'Proposed Quote: ${AppFormatters.currency(entry.quotedPrice!)}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.accepted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
