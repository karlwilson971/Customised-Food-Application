import 'dart:async';

import 'package:flutter/widgets.dart';

import '../config/cloud_config.dart';
import '../data/food_catalog.dart';
import '../models/analytics_event.dart';
import '../models/app_notification.dart';
import '../models/cloud_kitchen.dart';
import '../models/food_item.dart';
import '../models/macro_nutrients.dart';
import '../models/meal_request.dart';
import '../models/user_account.dart';
import '../repositories/cloud_backend_repository.dart';
import '../repositories/meal_prep_repository.dart';
import '../services/gemini_ops_agent_service.dart';
import '../services/ingredient_master_service.dart';
import '../services/kitchen_routing_service.dart';
import '../services/nutrition_lookup_service.dart';
import '../services/ops_agent_suite.dart';
import '../services/payment_service.dart';

export '../models/user_account.dart' show AppRole, UserAccount;
export '../services/kitchen_routing_service.dart' show RoutedKitchenMatch;

/// Central reactive store managing auth, multi-meal requests, multi-kitchen
/// quotes & counter-offers, fulfillment pipeline, kitchen inventory, and persistence.
class MealPrepStore extends ChangeNotifier {
  MealPrepStore({
    MealPrepRepository? repository,
    PaymentGateway? paymentGateway,
    NutritionLookupService? nutritionLookupService,
    IngredientMasterService? ingredientMasterService,
    GeminiOpsAgentService? geminiOpsAgentService,
    CloudRuntimeConfig? initialCloudConfig,
    List<MealRequest>? initialRequests,
    List<CloudKitchen>? initialKitchens,
    UserAccount? initialUser,
    AppRole initialRole = AppRole.customer,
    CloudKitchen? initialKitchen,
    String customerName = 'Alex Rivera',
    String customerAddress = 'Downtown Dubai, Boulevard Plaza Apt 14B',
    bool autoSignInDemo = true,
  })  : _cloudConfig = initialCloudConfig ?? CloudRuntimeConfig.fromEnvironment(),
        _repository = repository ?? CloudSyncMealPrepRepository(),
        paymentGateway = paymentGateway ?? const SimulatedEscrowPaymentGateway(),
        nutritionLookup = nutritionLookupService ?? NutritionLookupService(),
        ingredientMaster =
            ingredientMasterService ?? IngredientMasterService(),
        geminiAgent = geminiOpsAgentService ?? GeminiOpsAgentService(),
        _kitchens = List<CloudKitchen>.from(
          initialKitchens ?? kPartnerCloudKitchens,
        ),
        _requests = List<MealRequest>.from(
          initialRequests ?? _buildSeedRequests(),
        ),
        _notifications = _buildSeedNotifications(),
        _events = _buildSeedEvents(),
        _customerName = initialUser?.name ?? customerName,
        _customerAddress = (initialUser?.deliveryAddress.isNotEmpty ?? false)
            ? initialUser!.deliveryAddress
            : customerAddress {
    _activeKitchenId = initialKitchen?.id ?? _kitchens.first.id;
    if (initialUser != null) {
      _currentUser = initialUser;
      _role = initialUser.role;
      if (initialUser.kitchenId != null) {
        _activeKitchenId = initialUser.kitchenId!;
      }
    } else if (autoSignInDemo) {
      _role = initialRole;
      _currentUser = initialRole == AppRole.customer
          ? UserAccount(
              id: 'user_customer_1',
              name: _customerName,
              email: 'alex.rivera@macroprep.app',
              role: AppRole.customer,
              deliveryAddress: _customerAddress,
            )
          : UserAccount(
              id: 'user_kitchen_1',
              name: activeKitchen.name,
              email: 'ops@greenflamekitchen.com',
              role: AppRole.cloudKitchen,
              kitchenId: _activeKitchenId,
            );
    } else {
      _role = initialRole;
      _currentUser = null;
    }
  }

  final MealPrepRepository _repository;
  final PaymentGateway paymentGateway;
  final NutritionLookupService nutritionLookup;
  final IngredientMasterService ingredientMaster;
  final GeminiOpsAgentService geminiAgent;
  final KitchenRoutingService routingService = const KitchenRoutingService();

  Timer? _realtimeSyncTimer;
  bool _isSyncingNow = false;
  CloudRuntimeConfig _cloudConfig;
  bool _isHydrated = false;
  UserAccount? _currentUser;
  late AppRole _role;
  late String _activeKitchenId;
  String _customerName;
  String _customerAddress;
  final List<CloudKitchen> _kitchens;
  final List<MealRequest> _requests;
  final List<AppNotification> _notifications;
  final List<AnalyticsEvent> _events;
  int _idSequence = 200;

  bool get isHydrated => _isHydrated;
  bool get isSyncingNow => _isSyncingNow;
  CloudRuntimeConfig get cloudConfig => _cloudConfig;

  String get cloudSyncStatus {
    final repo = _repository;
    if (repo is CloudSyncMealPrepRepository) {
      return repo.lastSyncStatus;
    }
    return 'In-memory test repository';
  }

  Future<void> updateCloudConfig(CloudRuntimeConfig newConfig) async {
    _cloudConfig = newConfig;
    await newConfig.save();
    final repo = _repository;
    if (repo is CloudSyncMealPrepRepository) {
      repo.updateConfig(newConfig);
    }
    _syncRealtimeTimer();
    notifyListeners();
    _persist();
  }

  Future<(bool ok, String message)> testCloudConnection() async {
    final repo = _repository;
    if (repo is CloudSyncMealPrepRepository) {
      final result = await repo.testConnection();
      notifyListeners();
      return result;
    }
    return (false, 'Using local test repository.');
  }

  /// Pulls newer remote updates from Supabase/Firebase without logging out the local device.
  Future<bool> syncNow() async {
    final repo = _repository;
    if (repo is! CloudSyncMealPrepRepository ||
        !_cloudConfig.isCloudBackendEnabled ||
        _isSyncingNow) {
      return false;
    }
    _isSyncingNow = true;
    try {
      final poll = await repo.pollForRemoteChanges();
      if (poll.snapshot != null) {
        mergeRemoteSnapshot(poll.snapshot!);
        return true;
      }
      return false;
    } finally {
      _isSyncingNow = false;
      notifyListeners();
    }
  }

  /// Merges marketplace requests, kitchens, notifications, and events from another
  /// device while strictly preserving THIS device's signed-in account & role.
  void mergeRemoteSnapshot(MealPrepSnapshot snapshot) {
    _requests
      ..clear()
      ..addAll(snapshot.requests);
    if (snapshot.kitchens.isNotEmpty) {
      _kitchens
        ..clear()
        ..addAll(snapshot.kitchens);
    }
    _notifications
      ..clear()
      ..addAll(snapshot.notifications);
    if (snapshot.events.isNotEmpty) {
      _events
        ..clear()
        ..addAll(snapshot.events);
    }
    if (snapshot.idSequence > _idSequence) {
      _idSequence = snapshot.idSequence;
    }
    checkAndExpireTimedOutOrders();
    notifyListeners();
  }

  void _syncRealtimeTimer() {
    _realtimeSyncTimer?.cancel();
    _realtimeSyncTimer = null;
    if (_cloudConfig.isCloudBackendEnabled &&
        _repository is CloudSyncMealPrepRepository) {
      _realtimeSyncTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => syncNow(),
      );
    }
  }

  @override
  void dispose() {
    _realtimeSyncTimer?.cancel();
    super.dispose();
  }

  Future<GeminiOpsAnswer> askOpsAgent(String question) {
    return geminiAgent.askOpsAgent(
      question: question,
      report: opsReport,
      requests: _requests,
      events: _events,
      config: _cloudConfig,
    );
  }
  bool get isAuthenticated => _currentUser != null;
  UserAccount? get currentUser => _currentUser;
  AppRole get role => _role;
  String get customerName => _customerName;
  String get customerAddress => _customerAddress;

  List<CloudKitchen> get kitchens => List.unmodifiable(_kitchens);

  CloudKitchen get activeKitchen {
    for (final k in _kitchens) {
      if (k.id == _activeKitchenId) return k;
    }
    return _kitchens.first;
  }

  List<MealRequest> get requests => List.unmodifiable(_requests);

  List<AnalyticsEvent> get events => List.unmodifiable(_events);

  /// Live snapshot from the 4 middle-agent AI operators & marketplace analytics.
  OpsSuiteReport get opsReport => OpsAgentSuite.evaluate(
        requests: _requests,
        kitchens: _kitchens,
        ingredientMaster: ingredientMaster,
      );

  List<MealRequest> get favoriteRequests =>
      _requests.where((r) => r.isFavorite).toList(growable: false);

  /// Loads persisted state, cloud config, and the JSON Ingredient Master.
  Future<void> hydrate() async {
    await ingredientMaster.load();
    final savedConfig = await CloudRuntimeConfig.loadSaved();
    _cloudConfig = savedConfig;
    final repo = _repository;
    if (repo is CloudSyncMealPrepRepository) {
      repo.updateConfig(savedConfig);
    }
    if (_isHydrated) {
      notifyListeners();
      return;
    }
    final snapshot = await _repository.loadSnapshot();
    if (snapshot != null) {
      _requests
        ..clear()
        ..addAll(snapshot.requests);
      if (snapshot.kitchens.isNotEmpty) {
        _kitchens
          ..clear()
          ..addAll(snapshot.kitchens);
      }
      _notifications
        ..clear()
        ..addAll(snapshot.notifications);
      if (snapshot.events.isNotEmpty) {
        _events
          ..clear()
          ..addAll(snapshot.events);
      }
      _activeKitchenId = snapshot.activeKitchenId;
      _idSequence = snapshot.idSequence;
      if (snapshot.currentUser != null) {
        _currentUser = snapshot.currentUser;
        _role = snapshot.currentUser!.role;
        if (snapshot.currentUser!.role == AppRole.customer) {
          _customerName = snapshot.currentUser!.name;
          if (snapshot.currentUser!.deliveryAddress.isNotEmpty) {
            _customerAddress = snapshot.currentUser!.deliveryAddress;
          }
        }
      }
    }
    _isHydrated = true;
    _syncRealtimeTimer();
    notifyListeners();
  }

  void _persist() {
    _repository.saveSnapshot(
      MealPrepSnapshot(
        requests: List<MealRequest>.from(_requests),
        kitchens: List<CloudKitchen>.from(_kitchens),
        notifications: List<AppNotification>.from(_notifications),
        events: List<AnalyticsEvent>.from(_events),
        activeKitchenId: _activeKitchenId,
        idSequence: _idSequence,
        currentUser: _currentUser,
      ),
    );
  }

  String nextId(String prefix) {
    _idSequence += 1;
    return '${prefix}_$_idSequence';
  }

  // ---------------------------------------------------------------------------
  // Authentication & Role Switching
  // ---------------------------------------------------------------------------

  void signIn({
    required String email,
    required String name,
    required AppRole role,
    String deliveryAddress = '',
    String? kitchenId,
  }) {
    _role = role;
    if (role == AppRole.customer) {
      _customerName = name.trim();
      if (deliveryAddress.trim().isNotEmpty) {
        _customerAddress = deliveryAddress.trim();
      }
      _currentUser = UserAccount(
        id: nextId('usr'),
        name: _customerName,
        email: email.trim(),
        role: AppRole.customer,
        deliveryAddress: _customerAddress,
      );
    } else if (role == AppRole.operations) {
      _currentUser = UserAccount(
        id: nextId('usr'),
        name: name.trim().isEmpty ? 'MacroPrep Ops Lead' : name.trim(),
        email: email.trim(),
        role: AppRole.operations,
      );
    } else {
      final resolvedKitchenId = kitchenId ?? _activeKitchenId;
      _activeKitchenId = resolvedKitchenId;
      _currentUser = UserAccount(
        id: nextId('usr'),
        name: name.trim().isEmpty ? activeKitchen.name : name.trim(),
        email: email.trim(),
        role: AppRole.cloudKitchen,
        kitchenId: resolvedKitchenId,
      );
    }
    notifyListeners();
    _persist();
  }

  void signOut() {
    _currentUser = null;
    notifyListeners();
    _persist();
  }

  void setRole(AppRole newRole) {
    if (_role == newRole && _currentUser != null) return;
    _role = newRole;
    _currentUser = switch (newRole) {
      AppRole.customer => UserAccount(
          id: 'user_customer_1',
          name: _customerName,
          email: 'alex.rivera@macroprep.app',
          role: AppRole.customer,
          deliveryAddress: _customerAddress,
        ),
      AppRole.cloudKitchen => UserAccount(
          id: 'user_kitchen_1',
          name: activeKitchen.name,
          email: 'ops@${activeKitchen.id}.macroprep.app',
          role: AppRole.cloudKitchen,
          kitchenId: _activeKitchenId,
        ),
      AppRole.operations => const UserAccount(
          id: 'user_ops_1',
          name: 'MacroPrep Ops Lead',
          email: 'ai-ops@macroprep.app',
          role: AppRole.operations,
        ),
    };
    notifyListeners();
    _persist();
  }

  void setActiveKitchen(CloudKitchen kitchen) {
    if (_activeKitchenId == kitchen.id) return;
    _activeKitchenId = kitchen.id;
    if (_currentUser?.role == AppRole.cloudKitchen) {
      _currentUser = _currentUser!.copyWith(
        name: kitchen.name,
        kitchenId: kitchen.id,
      );
    }
    notifyListeners();
    _persist();
  }

  /// Toggles whether a partner kitchen is currently online & receiving routed offers.
  void setKitchenAcceptingOrders(String kitchenId, bool isAccepting) {
    final index = _kitchens.indexWhere((k) => k.id == kitchenId);
    if (index == -1) return;
    if (_kitchens[index].isAcceptingOrders == isAccepting) return;
    _kitchens[index] = _kitchens[index].copyWith(
      isAcceptingOrders: isAccepting,
    );
    notifyListeners();
    _persist();
  }

  void updateCustomerProfile({
    required String name,
    required String address,
  }) {
    _customerName = name.trim();
    _customerAddress = address.trim();
    if (_currentUser?.role == AppRole.customer) {
      _currentUser = _currentUser!.copyWith(
        name: _customerName,
        deliveryAddress: _customerAddress,
      );
    }
    notifyListeners();
    _persist();
  }

  // ---------------------------------------------------------------------------
  // Request Queries & Metrics
  // ---------------------------------------------------------------------------

  List<MealRequest> requestsByStatus(MealRequestStatus? status) {
    if (status == null) return requests;
    return _requests.where((r) => r.status == status).toList(growable: false);
  }

  List<MealRequest> get awaitingCustomerOrKitchenRequests =>
      _requests.where((r) => r.status.isAwaitingDecision).toList(growable: false);

  List<MealRequest> get activeFulfillmentRequests =>
      _requests.where((r) => r.status.isActiveFulfillment).toList(growable: false);

  List<MealRequest> get activeKitchenPipelineRequests => _requests
      .where(
        (r) =>
            (r.status.isActiveFulfillment ||
                r.status == MealRequestStatus.delivered) &&
            r.acceptedOffer?.kitchenId == _activeKitchenId,
      )
      .toList(growable: false);

  int countByStatus(MealRequestStatus status) =>
      _requests.where((r) => r.status == status).length;

  int get pendingCount =>
      countByStatus(MealRequestStatus.pending) +
      countByStatus(MealRequestStatus.offersReceived);

  int get offersReadyCount => countByStatus(MealRequestStatus.offersReceived);

  int get acceptedCount => _requests
      .where(
        (r) =>
            r.status.isActiveFulfillment ||
            r.status == MealRequestStatus.delivered,
      )
      .length;

  int get declinedCount =>
      countByStatus(MealRequestStatus.declined) +
      countByStatus(MealRequestStatus.expired);

  int get totalAcceptedMealBoxes => _requests
      .where((r) => r.status.isActiveFulfillment)
      .fold<int>(0, (sum, r) => sum + r.mealCount);

  int get activeKitchenBookedBoxes => _requests
      .where(
        (r) =>
            r.status.isActiveFulfillment &&
            r.acceptedOffer?.kitchenId == _activeKitchenId,
      )
      .fold<int>(0, (sum, r) => sum + r.mealCount);

  int get activeKitchenRemainingCapacity =>
      (activeKitchen.dailyBoxCapacity - activeKitchenBookedBoxes)
          .clamp(0, activeKitchen.dailyBoxCapacity);

  MealRequest? findById(String id) {
    for (final request in _requests) {
      if (request.id == id) return request;
    }
    return null;
  }

  /// Live preview of which partner kitchens will receive an offer from the Smart Relevance Router.
  List<RoutedKitchenMatch> previewRouting({
    required Set<DietaryTag> dietaryTags,
    required int mealCount,
    String deliveryZone = '',
    String? deliveryAddress,
    int maxKitchens = KitchenRoutingService.defaultMaxKitchens,
  }) {
    return routingService.rankMatchingKitchens(
      kitchens: _kitchens,
      dietaryTags: dietaryTags,
      mealCount: mealCount,
      deliveryZone: deliveryZone,
      deliveryAddress: deliveryAddress ?? _customerAddress,
      maxKitchens: maxKitchens,
    );
  }

  /// Awaiting requests routed specifically to the currently signed-in partner kitchen.
  List<MealRequest> get routedAwaitingRequestsForActiveKitchen =>
      awaitingCustomerOrKitchenRequests
          .where((r) => r.isRoutedToKitchen(_activeKitchenId))
          .toList(growable: false);

  /// Computes the relevance match info for the active kitchen on a specific request.
  RoutedKitchenMatch? matchForActiveKitchen(MealRequest request) {
    final matches = routingService.routeRequest(
      request: request,
      kitchens: [activeKitchen],
      maxKitchens: 1,
    );
    return matches.isEmpty ? null : matches.first;
  }

  /// Returns partner kitchens whose dietary certifications match the request.
  List<CloudKitchen> matchingKitchensFor({
    required Set<DietaryTag> dietaryTags,
  }) {
    return _kitchens
        .where((k) => k.isAcceptingOrders && k.matchesDietaryTags(dietaryTags))
        .toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Customer Actions (Multi-Meal Aware)
  // ---------------------------------------------------------------------------

  MealRequest submitRequest({
    required String title,
    required DateTime deliveryDate,
    required String deliveryWindow,
    required List<CustomMeal> meals,
    MacroNutrients? targetMacros,
    Set<DietaryTag> dietaryTags = const {},
    String allergies = '',
    String prepInstructions = '',
    RecurrenceFrequency recurrence = RecurrenceFrequency.oneTime,
    String deliveryZone = '',
  }) {
    final normalizedMeals = meals
        .map(
          (m) => m.copyWith(items: List<FoodItem>.unmodifiable(m.items)),
        )
        .toList(growable: false);
    final totalBoxes =
        normalizedMeals.fold<int>(0, (sum, m) => sum + m.quantity);

    final matches = previewRouting(
      dietaryTags: dietaryTags,
      mealCount: totalBoxes,
      deliveryZone: deliveryZone,
      deliveryAddress: _customerAddress,
    );
    final routedIds =
        matches.map((m) => m.kitchen.id).toList(growable: false);
    final routingSummary = matches.isEmpty
        ? 'Broadcast to all available kitchens (no exact zone/cert match)'
        : 'Routed to ${matches.length} matching kitchen${matches.length == 1 ? '' : 's'}: '
            '${matches.map((m) => '${m.kitchen.name} (${m.score}%)').join(', ')}';

    final now = DateTime.now();
    final request = MealRequest(
      id: nextId('req'),
      title: title.trim(),
      customerName: _customerName,
      deliveryAddress: _customerAddress,
      deliveryZone: deliveryZone.trim(),
      routedKitchenIds: routedIds,
      routingSummary: routingSummary,
      createdAt: now,
      deliveryDate: deliveryDate,
      deliveryWindow: deliveryWindow,
      meals: List<CustomMeal>.unmodifiable(normalizedMeals),
      targetMacros: targetMacros,
      dietaryTags: Set<DietaryTag>.unmodifiable(dietaryTags),
      allergies: allergies.trim(),
      prepInstructions: prepInstructions.trim(),
      status: MealRequestStatus.pending,
      recurrence: recurrence,
      negotiationRound: 0,
      awaitingTurn: NegotiationTurn.restaurant,
      turnStartedAt: now,
      negotiationHistory: const [],
    );
    _requests.insert(0, request);
    _pushNotification(
      recipientRole: AppRole.cloudKitchen,
      title: 'New Routed Custom Order',
      body:
          '${request.customerName} (${deliveryZone.trim().isNotEmpty ? deliveryZone.trim() : 'UAE'}) requested ${request.distinctMealCount} meal${request.distinctMealCount == 1 ? '' : 's'} (${request.mealCount} boxes) • 5:00 to respond.',
      requestId: request.id,
    );
    _recordEvent(
      type: AnalyticsEventType.requestSubmitted,
      summary:
          '${request.customerName} submitted "${request.title}" (${request.mealCount} boxes) • $routingSummary',
      requestId: request.id,
    );
    notifyListeners();
    _persist();
    return request;
  }

  void reviseAndResubmit({
    required String requestId,
    required String title,
    required DateTime deliveryDate,
    required String deliveryWindow,
    required List<CustomMeal> meals,
    MacroNutrients? targetMacros,
    Set<DietaryTag> dietaryTags = const {},
    String allergies = '',
    String prepInstructions = '',
    RecurrenceFrequency recurrence = RecurrenceFrequency.oneTime,
    String deliveryZone = '',
  }) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return;
    final normalizedMeals = meals
        .map(
          (m) => m.copyWith(items: List<FoodItem>.unmodifiable(m.items)),
        )
        .toList(growable: false);
    final totalBoxes =
        normalizedMeals.fold<int>(0, (sum, m) => sum + m.quantity);
    final resolvedZone = deliveryZone.trim().isNotEmpty
        ? deliveryZone.trim()
        : _requests[index].deliveryZone;
    final matches = previewRouting(
      dietaryTags: dietaryTags,
      mealCount: totalBoxes,
      deliveryZone: resolvedZone,
      deliveryAddress: _customerAddress,
    );
    final routedIds =
        matches.map((m) => m.kitchen.id).toList(growable: false);
    final routingSummary = matches.isEmpty
        ? 'Broadcast to all available kitchens'
        : 'Routed to ${matches.length} matching kitchen${matches.length == 1 ? '' : 's'}: '
            '${matches.map((m) => '${m.kitchen.name} (${m.score}%)').join(', ')}';

    final now = DateTime.now();
    _requests[index] = _requests[index].copyWith(
      title: title.trim(),
      deliveryDate: deliveryDate,
      deliveryWindow: deliveryWindow,
      deliveryZone: resolvedZone,
      routedKitchenIds: routedIds,
      routingSummary: routingSummary,
      meals: List<CustomMeal>.unmodifiable(normalizedMeals),
      targetMacros: targetMacros,
      clearTargetMacros: targetMacros == null,
      dietaryTags: Set<DietaryTag>.unmodifiable(dietaryTags),
      allergies: allergies.trim(),
      prepInstructions: prepInstructions.trim(),
      recurrence: recurrence,
      status: MealRequestStatus.pending,
      offers: const [],
      clearAcceptedOfferId: true,
      clearPaymentReceipt: true,
      createdAt: now,
      negotiationRound: 0,
      awaitingTurn: NegotiationTurn.restaurant,
      turnStartedAt: now,
      negotiationHistory: const [],
    );
    _pushNotification(
      recipientRole: AppRole.cloudKitchen,
      title: 'Revised Request Resubmitted',
      body: '$_customerName revised and resubmitted "${title.trim()}".',
      requestId: requestId,
    );
    notifyListeners();
    _persist();
  }

  bool cancelPendingRequest(String requestId) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1 || !_requests[index].status.isAwaitingDecision) {
      return false;
    }
    _requests.removeAt(index);
    notifyListeners();
    _persist();
    return true;
  }

  void toggleFavorite(String requestId) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return;
    _requests[index] =
        _requests[index].copyWith(isFavorite: !_requests[index].isFavorite);
    notifyListeners();
    _persist();
  }

  MealRequest? reorderRequest(String requestId) {
    final source = findById(requestId);
    if (source == null) return null;
    final clonedMeals = source.meals
        .map(
          (meal) => meal.copyWith(
            id: nextId('meal'),
            items: meal.items
                .map((i) => i.copyWith(id: nextId('item')))
                .toList(growable: false),
          ),
        )
        .toList(growable: false);
    return submitRequest(
      title: source.title,
      deliveryDate: DateTime.now().add(const Duration(days: 1)),
      deliveryWindow: source.deliveryWindow,
      meals: clonedMeals,
      targetMacros: source.targetMacros,
      dietaryTags: source.dietaryTags,
      allergies: source.allergies,
      prepInstructions: source.prepInstructions,
      recurrence: source.recurrence,
      deliveryZone: source.deliveryZone,
    );
  }

  /// Customer replies to a restaurant's offer/alternative with a counter-proposal
  /// (capped at [kMaxNegotiationExchanges] = 3 total exchanges, resetting the 5-min clock).
  bool submitCustomerAlternative({
    required String requestId,
    required String message,
    List<CustomMeal>? proposedMeals,
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();
    checkAndExpireTimedOutOrders(now: currentNow);
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    if (!current.canSendAnotherAlternative) return false;

    final nextRound = current.negotiationRound + 1;
    final nextMeals = proposedMeals ?? current.meals;
    final entry = NegotiationEntry(
      id: nextId('neg'),
      senderRole: AppRole.customer,
      senderName: current.customerName,
      timestamp: currentNow,
      roundNumber: nextRound,
      message: message.trim(),
      proposedMeals: proposedMeals,
    );

    _requests[index] = current.copyWith(
      meals: List<CustomMeal>.unmodifiable(nextMeals),
      status: MealRequestStatus.pending,
      negotiationRound: nextRound,
      awaitingTurn: NegotiationTurn.restaurant,
      turnStartedAt: currentNow,
      negotiationHistory: List<NegotiationEntry>.unmodifiable([
        ...current.negotiationHistory,
        entry,
      ]),
    );
    _pushNotification(
      recipientRole: AppRole.cloudKitchen,
      title: 'Customer Reply (Exchange $nextRound/$kMaxNegotiationExchanges)',
      body:
          '${current.customerName} replied on "${current.title}": ${message.trim()}. 5:00 to respond.',
      requestId: requestId,
    );
    _recordEvent(
      type: AnalyticsEventType.customerAlternativeSent,
      summary:
          '${current.customerName} sent exchange $nextRound/$kMaxNegotiationExchanges on "${current.title}"',
      requestId: requestId,
    );
    notifyListeners();
    _persist();
    return true;
  }

  /// Automatically closes any open negotiating order whose 5-minute turn timer has elapsed.
  int checkAndExpireTimedOutOrders({DateTime? now}) {
    final currentNow = now ?? DateTime.now();
    int expiredCount = 0;

    for (int i = 0; i < _requests.length; i++) {
      final req = _requests[i];
      if (!req.isTurnExpired(now: currentNow)) continue;

      final timedOutParty = req.awaitingTurn == NegotiationTurn.restaurant
          ? 'Restaurant'
          : 'Customer';
      _requests[i] = req.copyWith(
        status: MealRequestStatus.expired,
        awaitingTurn: NegotiationTurn.none,
      );
      _pushNotification(
        recipientRole: AppRole.customer,
        title: 'Order Closed (5-Min Timer Expired)',
        body:
            '"${req.title}" was closed automatically after the $timedOutParty 5-minute response window elapsed.',
        requestId: req.id,
      );
      _pushNotification(
        recipientRole: AppRole.cloudKitchen,
        title: 'Order Closed (5-Min Timer Expired)',
        body:
            '"${req.title}" closed automatically ($timedOutParty response window elapsed).',
        requestId: req.id,
      );
      _recordEvent(
        type: AnalyticsEventType.negotiationExpired,
        summary:
            '"${req.title}" auto-closed after $timedOutParty 5-minute timer expired (round ${req.negotiationRound}/$kMaxNegotiationExchanges)',
        requestId: req.id,
      );
      expiredCount += 1;
    }

    if (expiredCount > 0) {
      notifyListeners();
      _persist();
    }
    return expiredCount;
  }

  bool confirmOfferAndPay({
    required String requestId,
    required String offerId,
    required PaymentReceipt receipt,
    DateTime? now,
  }) {
    checkAndExpireTimedOutOrders(now: now);
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    if (!current.status.isAwaitingDecision) return false;
    KitchenOffer? selectedOffer;
    for (final offer in current.offers) {
      if (offer.id == offerId) {
        selectedOffer = offer;
        break;
      }
    }
    if (selectedOffer == null || !selectedOffer.isActionableQuote) {
      return false;
    }

    final List<CustomMeal> finalMeals;
    if (selectedOffer.proposedMeals != null &&
        selectedOffer.proposedMeals!.isNotEmpty) {
      finalMeals = selectedOffer.proposedMeals!;
    } else if (selectedOffer.proposedItems != null &&
        current.meals.length == 1) {
      finalMeals = [
        current.meals.first.copyWith(items: selectedOffer.proposedItems!),
      ];
    } else {
      finalMeals = current.meals;
    }

    _requests[index] = current.copyWith(
      meals: List<CustomMeal>.unmodifiable(finalMeals),
      status: MealRequestStatus.accepted,
      acceptedOfferId: selectedOffer.id,
      paymentReceipt: receipt,
      awaitingTurn: NegotiationTurn.none,
    );
    _pushNotification(
      recipientRole: AppRole.cloudKitchen,
      title: 'Order Paid & Confirmed!',
      body:
          '${current.customerName} accepted ${selectedOffer.kitchenName}\'s offer for "${current.title}" (${current.mealCount} boxes).',
      requestId: requestId,
    );
    _recordEvent(
      type: AnalyticsEventType.offerPaid,
      summary:
          '${current.customerName} paid AED ${receipt.totalPaid.toStringAsFixed(2)} for "${current.title}" (${selectedOffer.kitchenName})',
      requestId: requestId,
      kitchenId: selectedOffer.kitchenId,
      amount: receipt.totalPaid,
    );
    notifyListeners();
    _persist();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Cloud Kitchen Actions
  // ---------------------------------------------------------------------------

  bool submitKitchenQuote({
    required String requestId,
    required double quotedPrice,
    required int estimatedPrepMinutes,
    String kitchenNote = '',
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();
    checkAndExpireTimedOutOrders(now: currentNow);
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    if (!current.status.isAwaitingDecision) return false;
    final kitchen = activeKitchen;

    final updatedOffers = current.offers
        .where((o) => o.kitchenId != kitchen.id)
        .toList()
      ..add(
        KitchenOffer(
          id: nextId('off'),
          kitchenId: kitchen.id,
          kitchenName: kitchen.name,
          kitchenRating: kitchen.rating,
          type: KitchenOfferType.quote,
          createdAt: currentNow,
          quotedPrice: quotedPrice,
          estimatedPrepMinutes: estimatedPrepMinutes,
          kitchenNote: kitchenNote.trim(),
        ),
      );

    _requests[index] = current.copyWith(
      status: MealRequestStatus.offersReceived,
      offers: List<KitchenOffer>.unmodifiable(updatedOffers),
      awaitingTurn: NegotiationTurn.customer,
      turnStartedAt: currentNow,
    );
    _pushNotification(
      recipientRole: AppRole.customer,
      title: 'New Quote from ${kitchen.name}',
      body:
          'AED ${quotedPrice.toStringAsFixed(2)} • ${estimatedPrepMinutes}m prep for "${current.title}". Tap to review & checkout.',
      requestId: requestId,
    );
    _recordEvent(
      type: AnalyticsEventType.quoteSent,
      summary:
          '${kitchen.name} quoted AED ${quotedPrice.toStringAsFixed(2)} for "${current.title}"',
      requestId: requestId,
      kitchenId: kitchen.id,
      amount: quotedPrice,
    );
    notifyListeners();
    _persist();
    return true;
  }

  bool submitKitchenCounterOffer({
    required String requestId,
    required List<CustomMeal> proposedMeals,
    required double quotedPrice,
    required int estimatedPrepMinutes,
    required String kitchenNote,
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();
    checkAndExpireTimedOutOrders(now: currentNow);
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    if (!current.canSendAnotherAlternative) return false;
    final kitchen = activeKitchen;
    final nextRound = current.negotiationRound + 1;

    final updatedOffers = current.offers
        .where((o) => o.kitchenId != kitchen.id)
        .toList()
      ..add(
        KitchenOffer(
          id: nextId('off'),
          kitchenId: kitchen.id,
          kitchenName: kitchen.name,
          kitchenRating: kitchen.rating,
          type: KitchenOfferType.counterOffer,
          createdAt: currentNow,
          quotedPrice: quotedPrice,
          estimatedPrepMinutes: estimatedPrepMinutes,
          kitchenNote: kitchenNote.trim(),
          proposedMeals: List<CustomMeal>.unmodifiable(proposedMeals),
        ),
      );

    final entry = NegotiationEntry(
      id: nextId('neg'),
      senderRole: AppRole.cloudKitchen,
      senderName: kitchen.name,
      timestamp: currentNow,
      roundNumber: nextRound,
      message: kitchenNote.trim(),
      quotedPrice: quotedPrice,
      proposedMeals: proposedMeals,
    );

    _requests[index] = current.copyWith(
      status: MealRequestStatus.offersReceived,
      offers: List<KitchenOffer>.unmodifiable(updatedOffers),
      negotiationRound: nextRound,
      awaitingTurn: NegotiationTurn.customer,
      turnStartedAt: currentNow,
      negotiationHistory: List<NegotiationEntry>.unmodifiable([
        ...current.negotiationHistory,
        entry,
      ]),
    );
    _pushNotification(
      recipientRole: AppRole.customer,
      title: 'Counter-Offer from ${kitchen.name}',
      body:
          'Proposed portion adjustment at AED ${quotedPrice.toStringAsFixed(2)} for "${current.title}".',
      requestId: requestId,
    );
    _recordEvent(
      type: AnalyticsEventType.counterOfferSent,
      summary:
          '${kitchen.name} sent counter-offer (AED ${quotedPrice.toStringAsFixed(2)}) for "${current.title}"',
      requestId: requestId,
      kitchenId: kitchen.id,
      amount: quotedPrice,
    );
    notifyListeners();
    _persist();
    return true;
  }

  bool declineRequest({
    required String requestId,
    required String reason,
    String kitchenNote = '',
  }) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    final kitchen = activeKitchen;

    final updatedOffers = current.offers
        .where((o) => o.kitchenId != kitchen.id)
        .toList()
      ..add(
        KitchenOffer(
          id: nextId('off'),
          kitchenId: kitchen.id,
          kitchenName: kitchen.name,
          kitchenRating: kitchen.rating,
          type: KitchenOfferType.decline,
          createdAt: DateTime.now(),
          declineReason: reason.trim(),
          kitchenNote: kitchenNote.trim(),
        ),
      );

    final hasOtherActiveQuotes = updatedOffers.any((o) => o.isActionableQuote);
    _requests[index] = current.copyWith(
      status: hasOtherActiveQuotes
          ? MealRequestStatus.offersReceived
          : MealRequestStatus.declined,
      offers: List<KitchenOffer>.unmodifiable(updatedOffers),
      awaitingTurn: hasOtherActiveQuotes
          ? NegotiationTurn.customer
          : NegotiationTurn.none,
    );
    _pushNotification(
      recipientRole: AppRole.customer,
      title: '${kitchen.name} Declined Request',
      body: 'Reason: ${reason.trim()} ("${current.title}").',
      requestId: requestId,
    );
    _recordEvent(
      type: AnalyticsEventType.requestDeclined,
      summary:
          '${kitchen.name} declined "${current.title}" (${reason.trim()})',
      requestId: requestId,
      kitchenId: kitchen.id,
    );
    notifyListeners();
    _persist();
    return true;
  }

  bool advanceFulfillmentStatus(String requestId) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    final next = current.status.nextFulfillmentStep;
    if (next == null) return false;

    _requests[index] = current.copyWith(status: next);
    _pushNotification(
      recipientRole: AppRole.customer,
      title: 'Order Update: ${next.label}',
      body: '"${current.title}" is now ${next.label.toLowerCase()}.',
      requestId: requestId,
    );
    _recordEvent(
      type: AnalyticsEventType.fulfillmentAdvanced,
      summary: '"${current.title}" moved to ${next.label}',
      requestId: requestId,
      kitchenId: current.acceptedOffer?.kitchenId,
    );
    notifyListeners();
    _persist();
    return true;
  }

  bool reopenForReview(String requestId) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final now = DateTime.now();
    _requests[index] = _requests[index].copyWith(
      status: MealRequestStatus.pending,
      offers: const [],
      clearAcceptedOfferId: true,
      clearPaymentReceipt: true,
      negotiationRound: 0,
      awaitingTurn: NegotiationTurn.restaurant,
      turnStartedAt: now,
      negotiationHistory: const [],
    );
    notifyListeners();
    _persist();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Cloud Kitchen Profile, Capacity & Certifications (No Ingredient Inventory)
  // ---------------------------------------------------------------------------

  void updateKitchenCapacity(int newCapacity) {
    final idx = _kitchens.indexWhere((k) => k.id == _activeKitchenId);
    if (idx == -1) return;
    _kitchens[idx] = _kitchens[idx].copyWith(
      dailyBoxCapacity: newCapacity.clamp(5, 200),
    );
    notifyListeners();
    _persist();
  }

  void toggleKitchenCertification(DietaryTag tag) {
    final idx = _kitchens.indexWhere((k) => k.id == _activeKitchenId);
    if (idx == -1) return;
    final kitchen = _kitchens[idx];
    final nextCerts = Set<DietaryTag>.from(kitchen.certifications);
    if (nextCerts.contains(tag)) {
      nextCerts.remove(tag);
    } else {
      nextCerts.add(tag);
    }
    _kitchens[idx] = kitchen.copyWith(certifications: nextCerts);
    notifyListeners();
    _persist();
  }

  // ---------------------------------------------------------------------------
  // AI Agent Actions & Telemetry Logging
  // ---------------------------------------------------------------------------

  String executeAgentAction(AgentInsight insight) {
    final req = insight.requestId != null ? findById(insight.requestId!) : null;
    final title = req?.title ?? insight.title;

    switch (insight.actionType) {
      case AgentActionType.nudgeKitchens:
        _pushNotification(
          recipientRole: AppRole.cloudKitchen,
          title: 'SLA Nudge: Pending Meal Request',
          body:
              'AI Routing Agent flagged "$title" awaiting quotes. Tap to review and accept or decline.',
          requestId: insight.requestId,
        );
        _recordEvent(
          type: AnalyticsEventType.agentActionTriggered,
          summary: 'Routing Agent nudged partner kitchens for "$title"',
          requestId: insight.requestId,
        );
        notifyListeners();
        _persist();
        return 'Nudge sent to partner cloud kitchens for "$title".';
      case AgentActionType.nudgeCustomerCheckout:
        _pushNotification(
          recipientRole: AppRole.customer,
          title: 'Quotes Waiting for Your Approval',
          body:
              'Multiple kitchens quoted "$title". Tap to compare offers and confirm checkout.',
          requestId: insight.requestId,
        );
        _recordEvent(
          type: AnalyticsEventType.agentActionTriggered,
          summary: 'Routing Agent reminded customer to review offers on "$title"',
          requestId: insight.requestId,
        );
        notifyListeners();
        _persist();
        return 'Checkout reminder sent to customer for "$title".';
      case AgentActionType.sendWinBackNudge:
        _pushNotification(
          recipientRole: AppRole.customer,
          title: 'AI Swap Suggestion for "$title"',
          body: insight.detail,
          requestId: insight.requestId,
        );
        _recordEvent(
          type: AnalyticsEventType.agentActionTriggered,
          summary: 'Retention Agent sent swap suggestion for declined "$title"',
          requestId: insight.requestId,
        );
        notifyListeners();
        _persist();
        return 'Win-back swap suggestion sent to customer.';
      case AgentActionType.alertAllergenConflict:
        _pushNotification(
          recipientRole: AppRole.customer,
          title: 'Allergen Safety Check: "$title"',
          body: insight.detail,
          requestId: insight.requestId,
        );
        _pushNotification(
          recipientRole: AppRole.cloudKitchen,
          title: 'Allergen Safety Flag: "$title"',
          body: insight.detail,
          requestId: insight.requestId,
        );
        _recordEvent(
          type: AnalyticsEventType.agentActionTriggered,
          summary: 'Allergen QA Agent alerted customer & kitchen on "$title"',
          requestId: insight.requestId,
        );
        notifyListeners();
        _persist();
        return 'Allergen safety alert dispatched to customer and kitchens.';
      case AgentActionType.none:
        return 'Insight reviewed.';
    }
  }

  void _recordEvent({
    required AnalyticsEventType type,
    required String summary,
    String? requestId,
    String? kitchenId,
    double? amount,
  }) {
    _events.insert(
      0,
      AnalyticsEvent(
        id: nextId('evt'),
        type: type,
        timestamp: DateTime.now(),
        summary: summary,
        requestId: requestId,
        kitchenId: kitchenId,
        amount: amount,
      ),
    );
  }

  static List<AnalyticsEvent> _buildSeedEvents() {
    final now = DateTime.now();
    return [
      AnalyticsEvent(
        id: 'evt_1',
        type: AnalyticsEventType.counterOfferSent,
        timestamp: now.subtract(const Duration(minutes: 12)),
        summary:
            'MacroForge Prep Co. sent counter-offer (AED 172.00) for "Weekday Lean Cut 2-Meal Plan"',
        requestId: 'req_1',
        kitchenId: 'kitchen_macroforge',
        amount: 172.00,
      ),
      AnalyticsEvent(
        id: 'evt_2',
        type: AnalyticsEventType.quoteSent,
        timestamp: now.subtract(const Duration(minutes: 18)),
        summary:
            'GreenFlame Cloud Kitchen quoted AED 182.00 for "Weekday Lean Cut 2-Meal Plan"',
        requestId: 'req_1',
        kitchenId: 'kitchen_greenflame',
        amount: 182.00,
      ),
      AnalyticsEvent(
        id: 'evt_3',
        type: AnalyticsEventType.requestSubmitted,
        timestamp: now.subtract(const Duration(minutes: 42)),
        summary:
            'Alex Rivera submitted "Weekday Lean Cut 2-Meal Plan" (2 meals, 5 boxes)',
        requestId: 'req_1',
      ),
      AnalyticsEvent(
        id: 'evt_4',
        type: AnalyticsEventType.fulfillmentAdvanced,
        timestamp: now.subtract(const Duration(hours: 1)),
        summary: '"High-Carb Runner Recovery Bowls" moved to Weighed & Packed',
        requestId: 'req_3',
        kitchenId: 'kitchen_greenflame',
      ),
      AnalyticsEvent(
        id: 'evt_5',
        type: AnalyticsEventType.offerPaid,
        timestamp: now.subtract(const Duration(hours: 3, minutes: 30)),
        summary:
            'Alex Rivera paid AED 272.99 for "High-Carb Runner Recovery Bowls" (GreenFlame Cloud Kitchen)',
        requestId: 'req_3',
        kitchenId: 'kitchen_greenflame',
        amount: 272.99,
      ),
      AnalyticsEvent(
        id: 'evt_6',
        type: AnalyticsEventType.requestDeclined,
        timestamp: now.subtract(const Duration(hours: 20)),
        summary:
            'Verdant Bowl Lab declined "Plant-Based Tofu & Truffle Risotto Prep" (Allergen cross-contamination risk in facility)',
        requestId: 'req_4',
        kitchenId: 'kitchen_verdant',
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Notifications
  // ---------------------------------------------------------------------------

  List<AppNotification> get notificationsForCurrentRole => _notifications
      .where((n) => n.recipientRole == _role)
      .toList(growable: false);

  int get unreadNotificationCount => _notifications
      .where((n) => n.recipientRole == _role && !n.isRead)
      .length;

  void markAllNotificationsRead() {
    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].recipientRole == _role &&
          !_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
      _persist();
    }
  }

  void _pushNotification({
    required AppRole recipientRole,
    required String title,
    required String body,
    String? requestId,
  }) {
    _notifications.insert(
      0,
      AppNotification(
        id: nextId('notif'),
        recipientRole: recipientRole,
        title: title,
        body: body,
        createdAt: DateTime.now(),
        requestId: requestId,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Multi-Meal Seed Data
  // ---------------------------------------------------------------------------

  static List<AppNotification> _buildSeedNotifications() {
    final now = DateTime.now();
    return [
      AppNotification(
        id: 'notif_1',
        recipientRole: AppRole.customer,
        title: '2 Kitchen Offers Ready!',
        body:
            'GreenFlame Cloud Kitchen and MacroForge Prep Co. sent quotes for "Weekday Lean Cut 2-Meal Plan".',
        createdAt: now.subtract(const Duration(minutes: 12)),
        requestId: 'req_1',
      ),
      AppNotification(
        id: 'notif_2',
        recipientRole: AppRole.customer,
        title: 'Order Update: Weighed & Packed',
        body:
            '"High-Carb Runner Recovery Bowls" passed macro QA & box labeling.',
        createdAt: now.subtract(const Duration(hours: 1)),
        requestId: 'req_3',
        isRead: true,
      ),
      AppNotification(
        id: 'notif_3',
        recipientRole: AppRole.cloudKitchen,
        title: 'New Custom Meal Request',
        body: 'Maya Chen requested 4× "Keto Baked Salmon & Asparagus".',
        createdAt: now.subtract(const Duration(hours: 2)),
        requestId: 'req_2',
      ),
    ];
  }

  static List<MealRequest> _buildSeedRequests() {
    final now = DateTime.now();
    const lunchMeal = CustomMeal(
      id: 'meal_1a',
      name: 'Lunch — Grilled Chicken & Rice',
      quantity: 3,
      targetMacros: MacroNutrients(proteinGrams: 60, carbsGrams: 55, fatGrams: 15),
      items: [
        FoodItem(
          id: 'item_1',
          templateId: 'ing_grilled_chicken_breast',
          name: 'Grilled Chicken Breast',
          portionGrams: 180,
          category: FoodCategory.protein,
          macros: MacroNutrients(proteinGrams: 55.8, carbsGrams: 0, fatGrams: 6.5),
          prepNote: 'No butter, dry herb rub only',
        ),
        FoodItem(
          id: 'item_2',
          templateId: 'ing_jasmine_rice',
          name: 'Steamed Jasmine Rice',
          portionGrams: 160,
          category: FoodCategory.carbohydrate,
          macros: MacroNutrients(proteinGrams: 4.3, carbsGrams: 45.1, fatGrams: 0.5),
          prepNote: 'Weighed cooked',
        ),
        FoodItem(
          id: 'item_3',
          templateId: 'ing_broccoli',
          name: 'Steamed Broccoli Florets',
          portionGrams: 120,
          category: FoodCategory.vegetable,
          macros: MacroNutrients(proteinGrams: 2.9, carbsGrams: 8.6, fatGrams: 0.5),
          prepNote: 'Lightly salted',
        ),
        FoodItem(
          id: 'item_4',
          templateId: 'ing_avocado',
          name: 'Fresh Sliced Avocado',
          portionGrams: 50,
          category: FoodCategory.healthyFat,
          macros: MacroNutrients(proteinGrams: 1.0, carbsGrams: 4.3, fatGrams: 7.4),
          prepNote: 'Packed separately with lime',
        ),
        FoodItem(
          id: 'item_4b',
          templateId: 'ing_tzatziki',
          name: 'Greek Yogurt Tzatziki',
          portionGrams: 40,
          category: FoodCategory.sauceOrSeasoning,
          macros: MacroNutrients(proteinGrams: 2.4, carbsGrams: 2.2, fatGrams: 0.8),
          condimentPlacement: CondimentPlacement.onTheSide,
        ),
      ],
    );

    const dinnerMeal = CustomMeal(
      id: 'meal_1b',
      name: 'Dinner — Sea Bass & Sweet Potato',
      quantity: 2,
      targetMacros: MacroNutrients(proteinGrams: 42, carbsGrams: 40, fatGrams: 10),
      items: [
        FoodItem(
          id: 'item_1d',
          templateId: 'ing_grilled_sea_bass',
          name: 'Grilled Mediterranean Sea Bass',
          portionGrams: 160,
          category: FoodCategory.protein,
          macros: MacroNutrients(proteinGrams: 37.8, carbsGrams: 0, fatGrams: 4.2),
          prepNote: 'Lemon herbs, oven-roasted',
        ),
        FoodItem(
          id: 'item_2d',
          templateId: 'ing_sweet_potato',
          name: 'Roasted Sweet Potato Cubes',
          portionGrams: 170,
          category: FoodCategory.carbohydrate,
          macros: MacroNutrients(proteinGrams: 3.4, carbsGrams: 35.2, fatGrams: 0.3),
        ),
        FoodItem(
          id: 'item_3d',
          templateId: 'ing_asparagus',
          name: 'Charred Asparagus Spears',
          portionGrams: 110,
          category: FoodCategory.vegetable,
          macros: MacroNutrients(proteinGrams: 2.6, carbsGrams: 4.5, fatGrams: 0.2),
        ),
        FoodItem(
          id: 'item_4d',
          templateId: 'ing_chimichurri',
          name: 'Fresh Herb Chimichurri',
          portionGrams: 20,
          category: FoodCategory.sauceOrSeasoning,
          macros: MacroNutrients(proteinGrams: 0.2, carbsGrams: 0.7, fatGrams: 5.6),
          condimentPlacement: CondimentPlacement.withinMeal,
        ),
      ],
    );

    return [
      MealRequest(
        id: 'req_1',
        title: 'Weekday Lean Cut 2-Meal Plan',
        customerName: 'Alex Rivera',
        deliveryAddress: '742 Evergreen Terrace, Apt 4B',
        createdAt: now.subtract(const Duration(minutes: 42)),
        deliveryDate: now.add(const Duration(days: 1)),
        deliveryWindow: '11:30 AM - 01:30 PM',
        meals: const [lunchMeal, dinnerMeal],
        recurrence: RecurrenceFrequency.weekly,
        isFavorite: true,
        targetMacros: const MacroNutrients(
          proteinGrams: 54,
          carbsGrams: 50,
          fatGrams: 12,
        ),
        dietaryTags: const {
          DietaryTag.highProtein,
          DietaryTag.dairyFree,
          DietaryTag.lowSodium,
        },
        allergies: 'Peanuts',
        prepInstructions:
            'Label Lunch and Dinner boxes separately with macro totals on each lid.',
        status: MealRequestStatus.offersReceived,
        negotiationRound: 1,
        awaitingTurn: NegotiationTurn.customer,
        turnStartedAt: now,
        negotiationHistory: [
          NegotiationEntry(
            id: 'neg_seed_1',
            senderRole: AppRole.cloudKitchen,
            senderName: 'MacroForge Prep Co.',
            timestamp: now.subtract(const Duration(seconds: 20)),
            roundNumber: 1,
            quotedPrice: 172.00,
            message:
                'Alternative: Bumped chicken in Lunch to 195g to nail 60g+ protein per box — AED 10.00 less.',
          ),
        ],
        offers: [
          KitchenOffer(
            id: 'off_1',
            kitchenId: 'kitchen_greenflame',
            kitchenName: 'GreenFlame Cloud Kitchen',
            kitchenRating: 4.9,
            type: KitchenOfferType.quote,
            createdAt: now.subtract(const Duration(minutes: 18)),
            quotedPrice: 182.00,
            estimatedPrepMinutes: 55,
            kitchenNote:
                'Both Lunch (3×) and Dinner (2×) confirmed to exact weights (AED 36.40/box). Nut-free station reserved.',
          ),
          KitchenOffer(
            id: 'off_2',
            kitchenId: 'kitchen_macroforge',
            kitchenName: 'MacroForge Prep Co.',
            kitchenRating: 4.8,
            type: KitchenOfferType.counterOffer,
            createdAt: now.subtract(const Duration(minutes: 12)),
            quotedPrice: 172.00,
            estimatedPrepMinutes: 50,
            kitchenNote:
                'Bumped chicken in Lunch to 195g to nail 60g+ protein per box — AED 10.00 less (AED 34.40/box).',
            proposedMeals: [
              lunchMeal.copyWith(
                items: [
                  lunchMeal.items[0].withPortionGrams(195),
                  lunchMeal.items[1],
                  lunchMeal.items[2],
                  lunchMeal.items[3],
                ],
              ),
              dinnerMeal,
            ],
          ),
        ],
      ),
      MealRequest(
        id: 'req_2',
        title: 'Keto Baked Salmon & Asparagus',
        customerName: 'Maya Chen',
        deliveryAddress: '1908 Ocean View Blvd, Suite 12',
        createdAt: now.subtract(const Duration(hours: 2)),
        deliveryDate: now.add(const Duration(days: 1)),
        deliveryWindow: '04:00 PM - 06:00 PM',
        meals: const [
          CustomMeal(
            id: 'meal_2a',
            name: 'Keto Salmon Box',
            quantity: 4,
            targetMacros:
                MacroNutrients(proteinGrams: 42, carbsGrams: 10, fatGrams: 38),
            items: [
              FoodItem(
                id: 'item_5',
                templateId: 'ing_baked_atlantic_salmon',
                name: 'Baked Atlantic Salmon',
                portionGrams: 180,
                category: FoodCategory.protein,
                macros: MacroNutrients(
                  proteinGrams: 39.8,
                  carbsGrams: 0,
                  fatGrams: 22.3,
                ),
                prepNote: 'Lemon garlic, skin removed',
              ),
              FoodItem(
                id: 'item_6',
                templateId: 'ing_asparagus',
                name: 'Charred Asparagus Spears',
                portionGrams: 130,
                category: FoodCategory.vegetable,
                macros: MacroNutrients(
                  proteinGrams: 3.1,
                  carbsGrams: 5.3,
                  fatGrams: 0.3,
                ),
                prepNote: 'Olive oil mist only',
              ),
              FoodItem(
                id: 'item_7',
                templateId: 'ing_olive_oil',
                name: 'Extra Virgin Olive Oil Drizzle',
                portionGrams: 15,
                category: FoodCategory.healthyFat,
                macros: MacroNutrients(
                  proteinGrams: 0,
                  carbsGrams: 0,
                  fatGrams: 15.0,
                ),
                prepNote: 'Side cup',
              ),
            ],
          ),
        ],
        targetMacros: const MacroNutrients(
          proteinGrams: 42,
          carbsGrams: 10,
          fatGrams: 38,
        ),
        dietaryTags: const {DietaryTag.keto, DietaryTag.glutenFree},
        allergies: 'Shellfish',
        prepInstructions:
            'Keep carbs strictly under 10g per container. No sugary glazes.',
        status: MealRequestStatus.pending,
        negotiationRound: 0,
        awaitingTurn: NegotiationTurn.restaurant,
        turnStartedAt: now,
      ),
      MealRequest(
        id: 'req_3',
        title: 'High-Carb Runner Recovery Bowls',
        customerName: 'Alex Rivera',
        deliveryAddress: '742 Evergreen Terrace, Apt 4B',
        createdAt: now.subtract(const Duration(hours: 6)),
        deliveryDate: now.add(const Duration(days: 2)),
        deliveryWindow: '08:00 AM - 10:00 AM',
        isFavorite: true,
        recurrence: RecurrenceFrequency.weekly,
        meals: const [
          CustomMeal(
            id: 'meal_3a',
            name: 'Post-Run Sirloin & Sweet Potato',
            quantity: 6,
            targetMacros:
                MacroNutrients(proteinGrams: 55, carbsGrams: 75, fatGrams: 16),
            items: [
              FoodItem(
                id: 'item_8',
                templateId: 'ing_lean_beef_sirloin',
                name: 'Lean Beef Sirloin Steak',
                portionGrams: 170,
                category: FoodCategory.protein,
                macros: MacroNutrients(
                  proteinGrams: 45.9,
                  carbsGrams: 0,
                  fatGrams: 12.8,
                ),
                prepNote: 'Medium-well strips',
              ),
              FoodItem(
                id: 'item_9',
                templateId: 'ing_sweet_potato',
                name: 'Roasted Sweet Potato Cubes',
                portionGrams: 220,
                category: FoodCategory.carbohydrate,
                macros: MacroNutrients(
                  proteinGrams: 4.4,
                  carbsGrams: 45.5,
                  fatGrams: 0.4,
                ),
                prepNote: 'Cinnamon paprika roast',
              ),
              FoodItem(
                id: 'item_10',
                templateId: 'ing_quinoa',
                name: 'Tri-Color Quinoa',
                portionGrams: 120,
                category: FoodCategory.carbohydrate,
                macros: MacroNutrients(
                  proteinGrams: 5.3,
                  carbsGrams: 25.6,
                  fatGrams: 2.3,
                ),
              ),
              FoodItem(
                id: 'item_11',
                templateId: 'ing_spinach',
                name: 'Sauteed Baby Spinach',
                portionGrams: 100,
                category: FoodCategory.vegetable,
                macros: MacroNutrients(
                  proteinGrams: 2.9,
                  carbsGrams: 3.6,
                  fatGrams: 0.4,
                ),
              ),
            ],
          ),
        ],
        targetMacros: const MacroNutrients(
          proteinGrams: 55,
          carbsGrams: 75,
          fatGrams: 16,
        ),
        dietaryTags: const {DietaryTag.highProtein, DietaryTag.halal},
        prepInstructions: 'Vacuum-sealed trays preferred for 4-day freshness.',
        status: MealRequestStatus.packed,
        awaitingTurn: NegotiationTurn.none,
        acceptedOfferId: 'off_3',
        offers: [
          KitchenOffer(
            id: 'off_3',
            kitchenId: 'kitchen_greenflame',
            kitchenName: 'GreenFlame Cloud Kitchen',
            kitchenRating: 4.9,
            type: KitchenOfferType.quote,
            createdAt: now.subtract(const Duration(hours: 4)),
            quotedPrice: 234.00,
            estimatedPrepMinutes: 60,
            kitchenNote:
                'Halal sirloin verified and reserved (AED 39.00/box). All 6 trays weighed post-cook and vacuum sealed.',
          ),
        ],
        paymentReceipt: PaymentReceipt(
          transactionId: 'MP-882419-3',
          methodLabel: 'Apple Pay',
          subtotal: 234.00,
          serviceFee: 11.70,
          deliveryFee: 15.00,
          tax: 12.29,
          totalPaid: 272.99,
          paidAt: now.subtract(const Duration(hours: 3, minutes: 30)),
        ),
      ),
      MealRequest(
        id: 'req_4',
        title: 'Plant-Based Tofu & Truffle Risotto Prep',
        customerName: 'Alex Rivera',
        deliveryAddress: '742 Evergreen Terrace, Apt 4B',
        createdAt: now.subtract(const Duration(days: 1, hours: 3)),
        deliveryDate: now.add(const Duration(days: 1)),
        deliveryWindow: '06:30 PM - 08:30 PM',
        meals: const [
          CustomMeal(
            id: 'meal_4a',
            name: 'Tofu & Risotto Dinner',
            quantity: 3,
            targetMacros:
                MacroNutrients(proteinGrams: 40, carbsGrams: 55, fatGrams: 22),
            items: [
              FoodItem(
                id: 'item_12',
                templateId: 'ing_roasted_firm_tofu',
                name: 'Roasted Firm Tofu',
                portionGrams: 200,
                category: FoodCategory.protein,
                macros: MacroNutrients(
                  proteinGrams: 31.6,
                  carbsGrams: 4.8,
                  fatGrams: 17.4,
                ),
              ),
              FoodItem(
                id: 'item_13',
                name: 'Wild Mushroom Truffle Risotto',
                portionGrams: 220,
                category: FoodCategory.custom,
                macros: MacroNutrients(
                  proteinGrams: 7.0,
                  carbsGrams: 54.0,
                  fatGrams: 8.0,
                ),
                prepNote: 'Vegan cashew cream base',
              ),
            ],
          ),
        ],
        targetMacros: const MacroNutrients(
          proteinGrams: 40,
          carbsGrams: 55,
          fatGrams: 22,
        ),
        dietaryTags: const {DietaryTag.vegan, DietaryTag.dairyFree},
        allergies: 'Severe tree nut allergy (except coconut)',
        prepInstructions: 'Must use nut-free kitchen station.',
        status: MealRequestStatus.declined,
        awaitingTurn: NegotiationTurn.none,
        offers: [
          KitchenOffer(
            id: 'off_4',
            kitchenId: 'kitchen_verdant',
            kitchenName: 'Verdant Bowl Lab',
            kitchenRating: 4.7,
            type: KitchenOfferType.decline,
            createdAt: now.subtract(const Duration(hours: 20)),
            declineReason: 'Allergen cross-contamination risk in facility',
            kitchenNote:
                'Cashew cream conflicts with your tree nut allergy note. Revise to oat-cream risotto and resubmit!',
          ),
        ],
      ),
    ];
  }
}

/// InheritedNotifier scope for accessing [MealPrepStore] down the widget tree.
class MealPrepScope extends InheritedNotifier<MealPrepStore> {
  const MealPrepScope({
    super.key,
    required MealPrepStore store,
    required super.child,
  }) : super(notifier: store);

  static MealPrepStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MealPrepScope>();
    assert(scope != null, 'No MealPrepScope found in widget tree');
    return scope!.notifier!;
  }

  static MealPrepStore read(BuildContext context) {
    final element =
        context.getElementForInheritedWidgetOfExactType<MealPrepScope>();
    assert(element != null, 'No MealPrepScope found in widget tree');
    return (element!.widget as MealPrepScope).notifier!;
  }
}
