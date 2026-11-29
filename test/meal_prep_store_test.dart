import 'package:flutter_test/flutter_test.dart';
import 'package:macro_prep/models/food_item.dart';
import 'package:macro_prep/models/macro_nutrients.dart';
import 'package:macro_prep/models/meal_request.dart';
import 'package:macro_prep/repositories/meal_prep_repository.dart';
import 'package:macro_prep/services/payment_service.dart';
import 'package:macro_prep/state/meal_prep_store.dart';

void main() {
  group('MealPrepStore multi-meal marketplace lifecycle', () {
    late InMemoryMealPrepRepository repo;
    late MealPrepStore store;

    setUp(() {
      repo = InMemoryMealPrepRepository();
      store = MealPrepStore(
        repository: repo,
        initialRequests: const [],
      );
    });

    test(
      'customer submits multi-meal plan, receives quote & counter-offer, pays, and kitchen advances fulfillment',
      () async {
        const meal1 = CustomMeal(
          id: 'm1',
          name: 'Lunch — Chicken & Rice',
          quantity: 3,
          items: [
            FoodItem(
              id: 'i1',
              templateId: 'ing_grilled_chicken_breast',
              name: 'Grilled Chicken Breast',
              portionGrams: 200,
              category: FoodCategory.protein,
              macros:
                  MacroNutrients(proteinGrams: 62, carbsGrams: 0, fatGrams: 7.2),
            ),
            FoodItem(
              id: 'i2',
              templateId: 'ing_jasmine_rice',
              name: 'Steamed Jasmine Rice',
              portionGrams: 150,
              category: FoodCategory.carbohydrate,
              macros: MacroNutrients(
                proteinGrams: 4,
                carbsGrams: 42.3,
                fatGrams: 0.4,
              ),
            ),
          ],
        );

        const meal2 = CustomMeal(
          id: 'm2',
          name: 'Dinner — Salmon & Greens',
          quantity: 2,
          items: [
            FoodItem(
              id: 'i3',
              templateId: 'ing_baked_atlantic_salmon',
              name: 'Baked Atlantic Salmon',
              portionGrams: 160,
              category: FoodCategory.protein,
              macros: MacroNutrients(
                proteinGrams: 35.4,
                carbsGrams: 0,
                fatGrams: 19.8,
              ),
            ),
          ],
        );

        final submitted = store.submitRequest(
          title: '2-Meal Weekday Plan',
          deliveryDate: DateTime(2026, 12, 1),
          deliveryWindow: '11:30 AM - 01:30 PM',
          meals: const [meal1, meal2],
          targetMacros: const MacroNutrients(
            proteinGrams: 55,
            carbsGrams: 45,
            fatGrams: 14,
          ),
          allergies: 'Sesame',
        );

        expect(store.pendingCount, 1);
        expect(submitted.distinctMealCount, 2);
        expect(submitted.mealCount, 5);
        expect(submitted.meals[0].items.length, 2);
        expect(submitted.meals[1].items.length, 1);

        // Kitchen 1 sends exact quote
        final quoted = store.submitKitchenQuote(
          requestId: submitted.id,
          quotedPrice: 72.50,
          estimatedPrepMinutes: 60,
          kitchenNote: 'Weighed post-cook.',
        );
        expect(quoted, isTrue);

        // Kitchen 2 sends a multi-meal counter-offer
        store.setActiveKitchen(store.kitchens[1]);
        final countered = store.submitKitchenCounterOffer(
          requestId: submitted.id,
          proposedMeals: [
            meal1.copyWith(
              items: [
                meal1.items.first.withPortionGrams(210),
                meal1.items.last,
              ],
            ),
            meal2,
          ],
          quotedPrice: 69.00,
          estimatedPrepMinutes: 50,
          kitchenNote: 'Added 10g chicken to Lunch to hit exact protein target.',
        );
        expect(countered, isTrue);

        final withOffers = store.findById(submitted.id)!;
        expect(withOffers.status, MealRequestStatus.offersReceived);
        expect(withOffers.activeQuotes.length, 2);

        // Customer accepts counter-offer & completes escrow checkout
        final counterOffer = withOffers.activeQuotes.last;
        final breakdown =
            CheckoutPriceBreakdown.fromSubtotal(counterOffer.quotedPrice!);
        final receipt = await store.paymentGateway.authorizeAndCapture(
          requestId: submitted.id,
          breakdown: breakdown,
          method: PaymentMethodType.applePay,
        );

        final confirmed = store.confirmOfferAndPay(
          requestId: submitted.id,
          offerId: counterOffer.id,
          receipt: receipt,
        );
        expect(confirmed, isTrue);

        final paid = store.findById(submitted.id)!;
        expect(paid.status, MealRequestStatus.accepted);
        expect(paid.meals.first.items.first.portionGrams, 210);
        expect(paid.meals.length, 2);
        expect(paid.paymentReceipt?.totalPaid, breakdown.total);

        // Kitchen advances fulfillment stages all the way to Delivered
        expect(store.advanceFulfillmentStatus(submitted.id), isTrue);
        expect(store.findById(submitted.id)!.status, MealRequestStatus.prepping);
        expect(store.advanceFulfillmentStatus(submitted.id), isTrue);
        expect(store.findById(submitted.id)!.status, MealRequestStatus.packed);
        expect(store.advanceFulfillmentStatus(submitted.id), isTrue);
        expect(
          store.findById(submitted.id)!.status,
          MealRequestStatus.outForDelivery,
        );
        expect(store.advanceFulfillmentStatus(submitted.id), isTrue);
        expect(
          store.findById(submitted.id)!.status,
          MealRequestStatus.delivered,
        );
        expect(store.advanceFulfillmentStatus(submitted.id), isFalse);

        // Verify JSON persistence round-trip preserves both meals
        final rehydrated = MealPrepStore(
          repository: repo,
          initialRequests: const [],
        );
        await rehydrated.hydrate();
        final reloaded = rehydrated.findById(submitted.id)!;
        expect(reloaded.status, MealRequestStatus.delivered);
        expect(reloaded.distinctMealCount, 2);
        expect(reloaded.mealCount, 5);
      },
    );

    test(
      'kitchen decline, revise & resubmit, 1-tap reorder, and AI Ops agent telemetry',
      () {
        final submitted = store.submitRequest(
          title: 'Salmon Keto Boxes',
          deliveryDate: DateTime(2026, 12, 2),
          deliveryWindow: '04:00 PM - 06:00 PM',
          allergies: 'Shellfish',
          meals: const [
            CustomMeal(
              id: 'm1',
              name: 'Keto Salmon & Shrimp Box',
              quantity: 3,
              items: [
                FoodItem(
                  id: 'i1',
                  templateId: 'ing_baked_atlantic_salmon',
                  name: 'Baked Atlantic Salmon',
                  portionGrams: 180,
                  category: FoodCategory.protein,
                  macros: MacroNutrients(
                    proteinGrams: 40,
                    carbsGrams: 0,
                    fatGrams: 22,
                  ),
                ),
                FoodItem(
                  id: 'i1b',
                  templateId: 'ing_grilled_shrimp',
                  name: 'Garlic Grilled Shrimp',
                  portionGrams: 80,
                  category: FoodCategory.protein,
                  macros: MacroNutrients(
                    proteinGrams: 19,
                    carbsGrams: 0,
                    fatGrams: 0.3,
                  ),
                ),
              ],
            ),
          ],
        );

        // AI Allergen Safety Agent flags Shellfish allergy vs Shrimp automatically
        final report = store.opsReport;
        expect(report.criticalCount, greaterThanOrEqualTo(1));
        final allergenInsight = report.insights.first;
        final msg = store.executeAgentAction(allergenInsight);
        expect(msg, contains('Allergen safety alert'));
        expect(store.events, isNotEmpty);

        final declined = store.declineRequest(
          requestId: submitted.id,
          reason: 'Key ingredient currently out of stock',
          kitchenNote: 'Fresh salmon arrives Thursday.',
        );
        expect(declined, isTrue);
        expect(store.declinedCount, 1);

        store.reviseAndResubmit(
          requestId: submitted.id,
          title: 'Chicken Keto Boxes',
          deliveryDate: DateTime(2026, 12, 2),
          deliveryWindow: '04:00 PM - 06:00 PM',
          meals: const [
            CustomMeal(
              id: 'm1',
              name: 'Keto Chicken Box',
              quantity: 3,
              items: [
                FoodItem(
                  id: 'i2',
                  templateId: 'ing_grilled_chicken_breast',
                  name: 'Grilled Chicken Breast',
                  portionGrams: 180,
                  category: FoodCategory.protein,
                  macros: MacroNutrients(
                    proteinGrams: 55.8,
                    carbsGrams: 0,
                    fatGrams: 6.5,
                  ),
                ),
              ],
            ),
          ],
        );

        expect(store.findById(submitted.id)!.status, MealRequestStatus.pending);
        expect(store.declinedCount, 0);

        final reordered = store.reorderRequest(submitted.id);
        expect(reordered, isNotNull);
        expect(store.requests.length, 2);
      },
    );

    test(
      'enforces maximum 3 back-and-forth exchanges and 5-minute turn auto-closure',
      () {
        final t0 = DateTime(2026, 12, 1, 12, 0, 0);
        const meal = CustomMeal(
          id: 'm_neg',
          name: 'Lunch Bowl',
          quantity: 2,
          items: [
            FoodItem(
              id: 'i_neg',
              name: 'Grilled Chicken Breast',
              portionGrams: 180,
              category: FoodCategory.protein,
              macros:
                  MacroNutrients(proteinGrams: 55.8, carbsGrams: 0, fatGrams: 6.5),
            ),
          ],
        );

        final req = store.submitRequest(
          title: 'Negotiation Test Order',
          deliveryDate: DateTime(2026, 12, 2),
          deliveryWindow: '11:30 AM - 01:30 PM',
          meals: const [meal],
        );
        expect(req.negotiationRound, 0);
        expect(req.awaitingTurn, NegotiationTurn.restaurant);

        // Exchange 1: Restaurant sends alternative
        final r1 = store.submitKitchenCounterOffer(
          requestId: req.id,
          proposedMeals: const [meal],
          quotedPrice: 32.0,
          estimatedPrepMinutes: 40,
          kitchenNote: 'Alternative 1: 180g chicken thigh instead.',
          now: req.turnStartedAt.add(const Duration(minutes: 1)),
        );
        expect(r1, isTrue);
        expect(store.findById(req.id)!.negotiationRound, 1);
        expect(store.findById(req.id)!.awaitingTurn, NegotiationTurn.customer);

        // Exchange 2: Customer replies with counter-alternative
        final r2 = store.submitCustomerAlternative(
          requestId: req.id,
          message: 'Alternative 2: Keep breast at 160g please.',
          now: store.findById(req.id)!
              .turnStartedAt
              .add(const Duration(minutes: 1)),
        );
        expect(r2, isTrue);
        expect(store.findById(req.id)!.negotiationRound, 2);
        expect(
          store.findById(req.id)!.awaitingTurn,
          NegotiationTurn.restaurant,
        );

        // Exchange 3 (Final allowed): Restaurant sends final alternative
        final r3 = store.submitKitchenCounterOffer(
          requestId: req.id,
          proposedMeals: const [meal],
          quotedPrice: 30.0,
          estimatedPrepMinutes: 35,
          kitchenNote: 'Alternative 3: 160g breast confirmed at AED 110.',
          now: store.findById(req.id)!
              .turnStartedAt
              .add(const Duration(minutes: 1)),
        );
        expect(r3, isTrue);
        expect(store.findById(req.id)!.negotiationRound, 3);
        expect(store.findById(req.id)!.canSendAnotherAlternative, isFalse);

        // Exchange 4 MUST be blocked (max 3 exchanges reached)
        final r4 = store.submitCustomerAlternative(
          requestId: req.id,
          message: 'Trying a 4th back-and-forth exchange',
          now: store.findById(req.id)!
              .turnStartedAt
              .add(const Duration(minutes: 1)),
        );
        expect(r4, isFalse);
        expect(store.findById(req.id)!.negotiationRound, 3);

        // After 5 minutes with no acceptance, order automatically closes
        final expiredAt = store.findById(req.id)!
            .turnStartedAt
            .add(const Duration(minutes: 5, seconds: 1));
        final closedCount = store.checkAndExpireTimedOutOrders(now: expiredAt);
        expect(closedCount, 1);
        expect(store.findById(req.id)!.status, MealRequestStatus.expired);
        expect(store.findById(req.id)!.awaitingTurn, NegotiationTurn.none);

        // Unused variable guard
        expect(t0.year, 2026);
      },
    );

    test(
      'Phase 1 Smart Relevance Routing filters by UAE zone, dietary cert, and live online toggle, and multi-device merge preserves local session',
      () {
        final customerStore = MealPrepStore(
          repository: InMemoryMealPrepRepository(),
          initialRequests: const [],
          initialRole: AppRole.customer,
        );
        final kitchenStore = MealPrepStore(
          repository: InMemoryMealPrepRepository(),
          initialRequests: const [],
          initialRole: AppRole.cloudKitchen,
        );

        const veganMeal = CustomMeal(
          id: 'm_vegan',
          name: 'Tofu Power Bowl',
          quantity: 3,
          items: [
            FoodItem(
              id: 'i_tofu',
              templateId: 'tpl_crispy_tofu',
              name: 'Roasted Firm Tofu',
              portionGrams: 180,
              category: FoodCategory.protein,
              macros: MacroNutrients(
                proteinGrams: 28,
                carbsGrams: 4,
                fatGrams: 15,
              ),
            ),
          ],
        );

        // Vegan order should route ONLY to Verdant Bowl Lab
        final veganReq = customerStore.submitRequest(
          title: 'Vegan Business Bay Prep',
          deliveryDate: DateTime(2026, 12, 1),
          deliveryWindow: '11:30 AM - 01:30 PM',
          deliveryZone: 'Business Bay',
          dietaryTags: const {DietaryTag.vegan},
          meals: const [veganMeal],
        );
        expect(veganReq.routedKitchenIds, ['kitchen_verdant']);
        expect(veganReq.routingSummary, contains('Verdant Bowl Lab'));

        // Pause GreenFlame Cloud Kitchen -> must be excluded from new routing
        customerStore.setKitchenAcceptingOrders('kitchen_greenflame', false);
        final marinaReq = customerStore.submitRequest(
          title: 'Dubai Marina Keto Plan',
          deliveryDate: DateTime(2026, 12, 1),
          deliveryWindow: '04:00 PM - 06:00 PM',
          deliveryZone: 'Dubai Marina',
          dietaryTags: const {DietaryTag.highProtein},
          meals: const [veganMeal],
        );
        expect(
          marinaReq.routedKitchenIds.contains('kitchen_greenflame'),
          isFalse,
        );
        expect(marinaReq.routedKitchenIds.first, 'kitchen_macroforge');

        // Multi-device remote sync: Kitchen merges Customer's snapshot while staying logged in as Kitchen
        kitchenStore.mergeRemoteSnapshot(
          MealPrepSnapshot(
            requests: customerStore.requests,
            kitchens: customerStore.kitchens,
            notifications: customerStore.notificationsForCurrentRole,
            events: customerStore.events,
            activeKitchenId: customerStore.activeKitchen.id,
            idSequence: 999,
            currentUser: customerStore.currentUser,
          ),
        );
        expect(kitchenStore.role, AppRole.cloudKitchen);
        expect(kitchenStore.currentUser?.role, AppRole.cloudKitchen);
        expect(kitchenStore.requests.length, 2);
      },
    );
  });
}
