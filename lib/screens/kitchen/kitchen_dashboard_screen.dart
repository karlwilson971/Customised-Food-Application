import 'package:material_ui/material_ui.dart';

import '../../models/cloud_kitchen.dart';
import '../../models/meal_request.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/cloud_sync_sheet.dart';
import '../../widgets/macro_summary_card.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/role_switcher_bar.dart';
import '../../widgets/status_badge.dart';
import 'kitchen_review_screen.dart';

enum _QueueFilter { awaiting, declined, all }

/// Cloud Kitchen / Restaurant operations hub with 3 mobile tabs:
/// 1. Incoming Queue (Review, Accept/Quote, Counter-Offer, or Decline)
/// 2. Prep Pipeline (Advance confirmed & paid orders through Packing & Delivery)
/// 3. Profile (Dietary certifications, daily box capacity & account)
class KitchenDashboardScreen extends StatefulWidget {
  const KitchenDashboardScreen({super.key});

  @override
  State<KitchenDashboardScreen> createState() => _KitchenDashboardScreenState();
}

class _KitchenDashboardScreenState extends State<KitchenDashboardScreen> {
  int _tabIndex = 0;
  _QueueFilter _queueFilter = _QueueFilter.awaiting;
  bool _routedToMeOnly = true;
  String _searchQuery = '';

  void _openReview(String requestId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => KitchenReviewScreen(requestId: requestId),
      ),
    );
  }

  Future<void> _switchKitchen(BuildContext context, MealPrepStore store) async {
    final chosen = await showModalBottomSheet<CloudKitchen>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
              const Text(
                'Switch Active Cloud Kitchen',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              for (final kitchen in store.kitchens) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: store.activeKitchen.id == kitchen.id
                        ? AppColors.primary
                        : AppColors.canvas,
                    child: Icon(
                      Icons.soup_kitchen_rounded,
                      color: store.activeKitchen.id == kitchen.id
                          ? Colors.white
                          : AppColors.textSecondary,
                    ),
                  ),
                  title: Text(
                    kitchen.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${kitchen.neighborhood} • ${kitchen.specialties.join(', ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: store.activeKitchen.id == kitchen.id
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(kitchen),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      store.setActiveKitchen(chosen);
    }
  }

  List<MealRequest> _filteredQueue(MealPrepStore store) {
    final base = switch (_queueFilter) {
      _QueueFilter.awaiting => _routedToMeOnly
          ? store.routedAwaitingRequestsForActiveKitchen
          : store.awaitingCustomerOrKitchenRequests,
      _QueueFilter.declined =>
        store.requestsByStatus(MealRequestStatus.declined),
      _QueueFilter.all => store.requests,
    };
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return base;
    return base.where((r) {
      if (r.title.toLowerCase().contains(q)) return true;
      if (r.customerName.toLowerCase().contains(q)) return true;
      return r.items.any((item) => item.name.toLowerCase().contains(q));
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: const Text(
          'Kitchen Ops',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          NotificationBellButton(onOpenRequest: _openReview),
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: Center(child: RoleSwitcherBar()),
          ),
        ],
      ),
      body: switch (_tabIndex) {
        0 => _buildQueueTab(store),
        1 => _buildPipelineTab(store),
        _ => _buildProfileTab(store),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            selectedIcon: Icon(Icons.inbox_rounded),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            selectedIcon: Icon(Icons.local_shipping_rounded),
            label: 'Pipeline',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildKitchenHeader(MealPrepStore store) {
    final kitchen = store.activeKitchen;
    final cloudLive = store.cloudConfig.isCloudBackendEnabled;
    return SurfaceCard(
      child: Column(
        children: [
          InkWell(
            onTap: () => _switchKitchen(context, store),
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (kitchen.isAcceptingOrders
                            ? AppColors.primary
                            : AppColors.textMuted)
                        .withAlpha(24),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.storefront_rounded,
                    color: kitchen.isAcceptingOrders
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kitchen.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${kitchen.neighborhood} • ★ ${kitchen.rating.toStringAsFixed(1)} • ${store.activeKitchenRemainingCapacity} slots left',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Chip(
                  label: Text('Switch', style: TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.circle,
                size: 9,
                color: kitchen.isAcceptingOrders
                    ? AppColors.accepted
                    : AppColors.pending,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  kitchen.isAcceptingOrders
                      ? 'Online • Receiving routed offers'
                      : 'Paused • Hidden from new offers',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: kitchen.isAcceptingOrders
                        ? AppColors.accepted
                        : AppColors.pending,
                  ),
                ),
              ),
              Switch.adaptive(
                value: kitchen.isAcceptingOrders,
                onChanged: (v) =>
                    store.setKitchenAcceptingOrders(kitchen.id, v),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => showCloudSyncSheet(context),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: cloudLive ? AppColors.acceptedBg : AppColors.canvas,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: cloudLive
                          ? AppColors.accepted.withAlpha(120)
                          : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        cloudLive
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_sync_rounded,
                        size: 14,
                        color: cloudLive
                            ? AppColors.accepted
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        cloudLive ? 'Live' : 'Sync',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: cloudLive
                              ? AppColors.accepted
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQueueTab(MealPrepStore store) {
    final visible = _filteredQueue(store);
    final kitchen = store.activeKitchen;

    return RefreshIndicator(
      onRefresh: () async {
        await store.syncNow();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _buildKitchenHeader(store),
          const SizedBox(height: 12),
          Row(
            children: [
              _KitchenKpiTile(
                label: 'Routed Open',
                value: '${store.routedAwaitingRequestsForActiveKitchen.length}',
                accent: AppColors.pending,
              ),
              const SizedBox(width: 10),
              _KitchenKpiTile(
                label: 'In Pipeline',
                value: '${store.activeKitchenPipelineRequests.length}',
                accent: AppColors.accepted,
              ),
              const SizedBox(width: 10),
              _KitchenKpiTile(
                label: 'Boxes Left',
                value: '${store.activeKitchenRemainingCapacity}',
                accent: AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search by customer, meal title, or ingredient...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (value) => setState(() => _searchQuery = value),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _KitchenFilterChip(
                  label:
                      'Routed (${store.routedAwaitingRequestsForActiveKitchen.length})',
                  selected:
                      _queueFilter == _QueueFilter.awaiting && _routedToMeOnly,
                  onTap: () => setState(() {
                    _queueFilter = _QueueFilter.awaiting;
                    _routedToMeOnly = true;
                  }),
                ),
                const SizedBox(width: 8),
                _KitchenFilterChip(
                  label: 'All Open (${store.pendingCount})',
                  selected:
                      _queueFilter == _QueueFilter.awaiting && !_routedToMeOnly,
                  onTap: () => setState(() {
                    _queueFilter = _QueueFilter.awaiting;
                    _routedToMeOnly = false;
                  }),
                ),
                const SizedBox(width: 8),
                _KitchenFilterChip(
                  label: 'Declined (${store.declinedCount})',
                  selected: _queueFilter == _QueueFilter.declined,
                  onTap: () =>
                      setState(() => _queueFilter = _QueueFilter.declined),
                ),
                const SizedBox(width: 8),
                _KitchenFilterChip(
                  label: 'All (${store.requests.length})',
                  selected: _queueFilter == _QueueFilter.all,
                  onTap: () => setState(() => _queueFilter = _QueueFilter.all),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            const SurfaceCard(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 40,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'No meal requests in this queue',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'New customer requests routed to your zone will appear here immediately for quoting or review.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final request in visible) ...[
              _IncomingRequestCard(
                request: request,
                myOffer: request.offerFromKitchen(kitchen.id),
                match: store.matchForActiveKitchen(request),
                onTap: () => _openReview(request.id),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _buildPipelineTab(MealPrepStore store) {
    final orders = store.activeKitchenPipelineRequests;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _buildKitchenHeader(store),
        const SizedBox(height: 14),
        const Text(
          'Confirmed & Paid Fulfillment Pipeline',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Advance paid orders through Prepping, Weighing & Packing, and Delivery.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        if (orders.isEmpty)
          const SurfaceCard(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(
                  Icons.local_shipping_outlined,
                  size: 40,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 8),
                Text(
                  'No confirmed orders in this kitchen yet',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Once a customer accepts & pays for your quote, it lands here for prep.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          for (final order in orders) ...[
            SurfaceCard(
              onTap: () => _openReview(order.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusBadge(status: order.status, compact: true),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${order.mealCount} boxes • ${AppFormatters.shortDate(order.deliveryDate)}',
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
                  Text(
                    order.title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${order.customerName} • ${order.deliveryWindow}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (order.status.nextFulfillmentStep != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          final next = order.status.nextFulfillmentStep!;
                          store.advanceFulfillmentStatus(order.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '"${order.title}" → ${next.label}',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.fast_forward_rounded, size: 17),
                        label: Text(
                          'Mark as ${order.status.nextFulfillmentStep!.label}',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildProfileTab(MealPrepStore store) {
    final kitchen = store.activeKitchen;
    final capacityRatio = kitchen.dailyBoxCapacity > 0
        ? (store.activeKitchenBookedBoxes / kitchen.dailyBoxCapacity)
            .clamp(0.0, 1.0)
        : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _buildKitchenHeader(store),
        const SizedBox(height: 14),
        SurfaceCard(
          backgroundColor: AppColors.primary.withAlpha(14),
          borderColor: AppColors.primary.withAlpha(70),
          child: const Row(
            children: [
              Icon(Icons.handshake_outlined, color: AppColors.primary),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your kitchen manages its own ingredients internally. Review incoming requests and accept or quote only the orders you can fulfill.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Daily Meal Box Capacity',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Optional guidance for AI routing & workload',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: () =>
                        store.updateKitchenCapacity(kitchen.dailyBoxCapacity - 5),
                    icon: const Icon(Icons.remove_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '${kitchen.dailyBoxCapacity}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: () =>
                        store.updateKitchenCapacity(kitchen.dailyBoxCapacity + 5),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: capacityRatio,
                  minHeight: 8,
                  backgroundColor: AppColors.border,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${store.activeKitchenBookedBoxes} booked / ${kitchen.dailyBoxCapacity} max (${store.activeKitchenRemainingCapacity} boxes available today)',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kitchen Dietary Certifications',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: DietaryTag.values.map((tag) {
                  final certified = kitchen.certifications.contains(tag);
                  return FilterChip(
                    label: Text(tag.label),
                    selected: certified,
                    onSelected: (_) => store.toggleKitchenCertification(tag),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: store.signOut,
          icon: const Icon(Icons.logout_rounded, size: 17),
          label: const Text('Sign Out of Kitchen Account'),
        ),
      ],
    );
  }
}

class _KitchenKpiTile extends StatelessWidget {
  const _KitchenKpiTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KitchenFilterChip extends StatelessWidget {
  const _KitchenFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : AppColors.textPrimary,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surface,
      showCheckmark: false,
      onSelected: (_) => onTap(),
    );
  }
}

class _IncomingRequestCard extends StatelessWidget {
  const _IncomingRequestCard({
    required this.request,
    required this.myOffer,
    required this.onTap,
    this.match,
  });

  final MealRequest request;
  final KitchenOffer? myOffer;
  final RoutedKitchenMatch? match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      borderColor: request.status.isAwaitingDecision
          ? AppColors.primary.withAlpha(70)
          : AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusBadge(status: request.status, compact: true),
              if (request.hasAllergies) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.pendingBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 12,
                        color: AppColors.pending,
                      ),
                      SizedBox(width: 3),
                      Text(
                        'Allergy',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.pending,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AppFormatters.relativeTime(request.createdAt),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (match != null || request.deliveryZone.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.acceptedBg.withAlpha(150),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                match != null
                    ? '${match!.score}% Relevance Match • ${request.deliveryZone.isNotEmpty ? request.deliveryZone : match!.reasons.first}'
                    : 'Delivery Zone: ${request.deliveryZone}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accepted,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            request.title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${request.customerName}  •  ${request.distinctMealCount} meal${request.distinctMealCount == 1 ? '' : 's'} (${request.mealCount} boxes)  •  ${AppFormatters.shortDate(request.deliveryDate)}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          MacroPillStrip(macros: request.perMealMacros),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  myOffer != null
                      ? 'Your response: ${myOffer!.type.label}'
                      : '${request.items.length} ingredients • ${AppFormatters.batchWeight(request.perMealWeightGrams, request.mealCount)} total prep',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        myOffer != null ? FontWeight.w700 : FontWeight.w400,
                    color: myOffer != null
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                request.status.isAwaitingDecision ? 'Review →' : 'View →',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
