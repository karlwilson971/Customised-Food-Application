import 'package:material_ui/material_ui.dart';

import '../../data/food_catalog.dart';
import '../../models/meal_request.dart';
import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/cloud_sync_sheet.dart';
import '../../widgets/macro_summary_card.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/role_switcher_bar.dart';
import '../../widgets/status_badge.dart';
import 'create_meal_request_screen.dart';
import 'customer_request_detail_screen.dart';

enum _CustomerFilter { all, awaiting, active, declined }

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  int _tabIndex = 0;
  _CustomerFilter _filter = _CustomerFilter.all;

  Future<void> _openCreateScreen({MacroGoalPreset? preset}) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateMealRequestScreen(initialPreset: preset),
      ),
    );
    if (created == true && mounted) {
      setState(() {
        _tabIndex = 0;
        _filter = _CustomerFilter.all;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Meal request sent to partner cloud kitchens!'),
        ),
      );
    }
  }

  void _openRequestDetail(String requestId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomerRequestDetailScreen(requestId: requestId),
      ),
    );
  }

  Future<void> _editProfile(BuildContext context, MealPrepStore store) async {
    final nameCtrl = TextEditingController(text: store.customerName);
    final addrCtrl = TextEditingController(text: store.customerAddress);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delivery Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: addrCtrl,
              decoration: const InputDecoration(labelText: 'Delivery Address'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true &&
        nameCtrl.text.trim().isNotEmpty &&
        addrCtrl.text.trim().isNotEmpty) {
      store.updateCustomerProfile(
        name: nameCtrl.text,
        address: addrCtrl.text,
      );
    }
    nameCtrl.dispose();
    addrCtrl.dispose();
  }

  List<MealRequest> _filteredRequests(MealPrepStore store) {
    return switch (_filter) {
      _CustomerFilter.all => store.requests,
      _CustomerFilter.awaiting => store.awaitingCustomerOrKitchenRequests,
      _CustomerFilter.active => store.requests
          .where(
            (r) =>
                r.status.isActiveFulfillment ||
                r.status == MealRequestStatus.delivered,
          )
          .toList(growable: false),
      _CustomerFilter.declined =>
        store.requestsByStatus(MealRequestStatus.declined),
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: const Text(
          'MacroPrep',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          NotificationBellButton(onOpenRequest: _openRequestDetail),
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: Center(child: RoleSwitcherBar()),
          ),
        ],
      ),
      body: _tabIndex == 0
          ? _buildRequestsTab(store)
          : _buildPresetsAndProfileTab(store),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateScreen(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New Meal Request',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'My Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_outlined),
            selectedIcon: Icon(Icons.track_changes_rounded),
            label: 'Goals & Saved',
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsTab(MealPrepStore store) {
    final visibleRequests = _filteredRequests(store);

    return RefreshIndicator(
      onRefresh: () async {
        await store.syncNow();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
        children: [
        _CustomerSummaryBanner(store: store),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(
                label: 'All (${store.requests.length})',
                selected: _filter == _CustomerFilter.all,
                onTap: () => setState(() => _filter = _CustomerFilter.all),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label: 'Review & Offers (${store.pendingCount})',
                selected: _filter == _CustomerFilter.awaiting,
                onTap: () => setState(() => _filter = _CustomerFilter.awaiting),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label: 'Active / Done (${store.acceptedCount})',
                selected: _filter == _CustomerFilter.active,
                onTap: () => setState(() => _filter = _CustomerFilter.active),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label: 'Declined (${store.declinedCount})',
                selected: _filter == _CustomerFilter.declined,
                onTap: () => setState(() => _filter = _CustomerFilter.declined),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (visibleRequests.isEmpty)
          const SurfaceCard(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(
                  Icons.restaurant_outlined,
                  size: 40,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 10),
                Text(
                  'No meal requests in this filter',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Tap "New Meal Request" to list the foods and macros you want prepared.',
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
          for (final request in visibleRequests) ...[
            _CustomerRequestCard(
              request: request,
              onTap: () => _openRequestDetail(request.id),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildPresetsAndProfileTab(MealPrepStore store) {
    final favorites = store.favoriteRequests;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
      children: [
        SurfaceCard(
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primary.withAlpha(26),
                    child: const Icon(
                      Icons.person_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.customerName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          store.customerAddress,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _editProfile(context, store),
                    child: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      store.currentUser?.email ?? '',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => showCloudSyncSheet(context),
                    icon: Icon(
                      store.cloudConfig.isCloudBackendEnabled
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_sync_rounded,
                      size: 16,
                    ),
                    label: Text(
                      store.cloudConfig.isCloudBackendEnabled
                          ? 'Live Sync'
                          : 'Cloud Sync',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: store.signOut,
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text('Sign Out'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (favorites.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text(
            'Saved Favorites • 1-Tap Reorder',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (final fav in favorites) ...[
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fav.title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '${fav.mealCount}× boxes',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  MacroPillStrip(macros: fav.perMealMacros),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        store.reorderRequest(fav.id);
                        setState(() => _tabIndex = 0);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text('Reordered "${fav.title}" for tomorrow!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.replay_rounded, size: 17),
                      label: const Text('Reorder Batch for Tomorrow'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
        const SizedBox(height: 16),
        const Text(
          'Quick-Start Macro Presets',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Pick a macro template to pre-fill your target protein, carbs, and fats.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final preset in kMacroGoalPresets) ...[
          SurfaceCard(
            onTap: () => _openCreateScreen(preset: preset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        preset.name,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  preset.subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                MacroPillStrip(macros: preset.targetMacros),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _CustomerSummaryBanner extends StatelessWidget {
  const _CustomerSummaryBanner({required this.store});

  final MealPrepStore store;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hi ${store.customerName.split(' ').first}, build your exact meals',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Compare competing quotes from certified cloud kitchens and track every macro box.',
            style: TextStyle(
              color: Colors.white.withAlpha(220),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _BannerStat(
                label: 'Offers Ready',
                value: '${store.offersReadyCount}',
              ),
              const SizedBox(width: 10),
              _BannerStat(
                label: 'In Prep',
                value: '${store.activeFulfillmentRequests.length}',
              ),
              const SizedBox(width: 10),
              _BannerStat(
                label: 'Boxes Active',
                value: '${store.totalAcceptedMealBoxes}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BannerStat extends StatelessWidget {
  const _BannerStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(28),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withAlpha(215),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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

class _CustomerRequestCard extends StatelessWidget {
  const _CustomerRequestCard({required this.request, required this.onTap});

  final MealRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewLine = request.distinctMealCount > 1
        ? request.meals.map((m) => '${m.name} (${m.quantity}×)').join(' • ')
        : request.items.map((e) => e.name).take(3).join(' • ');
    final extraCount =
        request.distinctMealCount > 1 ? 0 : (request.items.length - 3);
    final offerCount = request.activeQuotes.length;
    final primary = request.primaryDecision;

    return SurfaceCard(
      onTap: onTap,
      borderColor: request.status == MealRequestStatus.offersReceived
          ? AppColors.protein.withAlpha(110)
          : AppColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusBadge(status: request.status, compact: true),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${request.distinctMealCount > 1 ? '${request.distinctMealCount} meals • ' : ''}${request.mealCount} boxes • ${AppFormatters.shortDate(request.deliveryDate)}',
                  textAlign: TextAlign.end,
                  maxLines: 1,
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
            children: [
              Expanded(
                child: Text(
                  request.title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (request.recurrence != RecurrenceFrequency.oneTime)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.repeat_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
              if (request.isFavorite)
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.favorite_rounded,
                    size: 16,
                    color: AppColors.declined,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            extraCount > 0 ? '$previewLine +$extraCount more' : previewLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          MacroPillStrip(macros: request.perMealMacros),
          if (request.status == MealRequestStatus.offersReceived &&
              offerCount > 0) ...[
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.local_offer_rounded,
                  size: 15,
                  color: AppColors.protein,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$offerCount kitchen offer${offerCount == 1 ? '' : 's'} ready to compare & checkout →',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.protein,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (primary != null) ...[
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  request.status == MealRequestStatus.declined
                      ? Icons.info_outline_rounded
                      : Icons.storefront_rounded,
                  size: 15,
                  color: request.status == MealRequestStatus.declined
                      ? AppColors.declined
                      : AppColors.accepted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    request.status == MealRequestStatus.declined
                        ? '${primary.kitchenName}: ${primary.declineReason ?? 'Declined'}'
                        : '${primary.kitchenName} • ${AppFormatters.currency(request.paymentReceipt?.totalPaid ?? primary.quotedPrice ?? 0)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: request.status == MealRequestStatus.declined
                          ? AppColors.declined
                          : AppColors.accepted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
