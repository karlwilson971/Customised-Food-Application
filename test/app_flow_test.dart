import 'package:flutter_test/flutter_test.dart';
import 'package:macro_prep/app.dart';
import 'package:macro_prep/models/food_item.dart';
import 'package:macro_prep/models/meal_request.dart';
import 'package:macro_prep/repositories/meal_prep_repository.dart';
import 'package:macro_prep/state/meal_prep_store.dart';
import 'package:material_ui/material_ui.dart';

void _useMobilePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets(
    'Customer can inspect multi-meal competing kitchen offers and complete escrow checkout',
    (WidgetTester tester) async {
      _useMobilePhoneViewport(tester);
      final store = MealPrepStore(repository: InMemoryMealPrepRepository());
      await tester.pumpWidget(
        MacroPrepApp(
          store: store,
          bypassMobileGuardForTest: true,
          enableHydration: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MacroPrep'), findsOneWidget);
      expect(find.text('Weekday Lean Cut 2-Meal Plan'), findsOneWidget);

      await tester.tap(find.text('Weekday Lean Cut 2-Meal Plan'));
      await tester.pumpAndSettle();

      expect(find.text('Kitchen Offers (2)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Accept Quote & Checkout'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Accept Quote & Checkout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accept Quote & Checkout'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm & Pay Escrow'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('Pay AED '));
      await tester.tap(find.textContaining('Pay AED '));
      await tester.pumpAndSettle();

      final updated = store.findById('req_1')!;
      expect(updated.status, MealRequestStatus.accepted);
      expect(updated.paymentReceipt, isNotNull);
      await tester.scrollUntilVisible(
        find.text('Live Fulfillment Progress'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Live Fulfillment Progress'), findsOneWidget);
    },
  );

  testWidgets(
    'Cloud Kitchen can review a pending request and decline it',
    (WidgetTester tester) async {
      _useMobilePhoneViewport(tester);
      final store = MealPrepStore(
        repository: InMemoryMealPrepRepository(),
        initialRole: AppRole.cloudKitchen,
      );
      await tester.pumpWidget(
        MacroPrepApp(
          store: store,
          bypassMobileGuardForTest: true,
          enableHydration: false,
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Keto Baked Salmon & Asparagus'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Keto Baked Salmon & Asparagus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keto Baked Salmon & Asparagus'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Confirm Decline'));
      await tester.tap(find.text('Confirm Decline'));
      await tester.pumpAndSettle();

      final updated = store.findById('req_2')!;
      expect(updated.status, MealRequestStatus.declined);
      expect(updated.primaryDecision?.declineReason, isNotEmpty);
    },
  );

  testWidgets(
    'Customer can build 2 separate meals with Ingredient Master autocomplete without mixing foods',
    (WidgetTester tester) async {
      _useMobilePhoneViewport(tester);
      final store = MealPrepStore(
        repository: InMemoryMealPrepRepository(),
        initialRequests: const [],
      );
      await tester.runAsync(() => store.ingredientMaster.load());
      await tester.pumpWidget(
        MacroPrepApp(
          store: store,
          bypassMobileGuardForTest: true,
          enableHydration: false,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New Meal Request'));
      await tester.pumpAndSettle();

      final verticalScrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );

      // Add Grilled Chicken Breast into Meal 1 via Custom Food Ingredient Master match
      await tester.scrollUntilVisible(
        find.text('Custom Food'),
        200,
        scrollable: verticalScrollable,
      );
      await tester.ensureVisible(find.text('Custom Food'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom Food'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Food Name'),
        'Grilled Chicken',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Grilled Chicken Breast'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Add Custom Food'));
      await tester.tap(find.text('Add Custom Food'));
      await tester.pumpAndSettle();

      expect(find.text('Grilled Chicken Breast'), findsOneWidget);

      // Add a condiment ("Tomato Ketchup") Mixed In via Custom Food autocomplete
      await tester.scrollUntilVisible(
        find.text('Custom Food'),
        200,
        scrollable: verticalScrollable,
      );
      await tester.ensureVisible(find.text('Custom Food'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom Food'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Food Name'),
        'Ketchup',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tomato Ketchup'));
      await tester.pumpAndSettle();

      // Switch Condiment Placement from On the Side -> Mixed In
      await tester.ensureVisible(find.text('Mixed In'));
      await tester.tap(find.text('Mixed In'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Add Custom Food'));
      await tester.tap(find.text('Add Custom Food'));
      await tester.pumpAndSettle();

      expect(find.text('Mixed In'), findsOneWidget);

      // Scroll back to top and tap "+ Add Meal" to create a completely separate Meal 2
      await tester.scrollUntilVisible(
        find.text('Add Meal'),
        -250,
        scrollable: verticalScrollable,
      );
      await tester.ensureVisible(find.text('Add Meal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Meal'));
      await tester.pumpAndSettle();

      // Meal 2 starts empty — Grilled Chicken Breast is NOT mixed into Meal 2
      expect(find.text('Grilled Chicken Breast'), findsNothing);

      // Add Baked Atlantic Salmon into Meal 2
      await tester.scrollUntilVisible(
        find.text('Custom Food'),
        200,
        scrollable: verticalScrollable,
      );
      await tester.ensureVisible(find.text('Custom Food'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom Food'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Food Name'),
        'Atlantic Salmon',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Baked Atlantic Salmon'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Add Custom Food'));
      await tester.tap(find.text('Add Custom Food'));
      await tester.pumpAndSettle();

      expect(find.text('Baked Atlantic Salmon'), findsOneWidget);

      // Fill overall plan title and submit
      await tester.scrollUntilVisible(
        find.widgetWithText(TextFormField, 'Meal Request Title'),
        250,
        scrollable: verticalScrollable,
      );
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Meal Request Title'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Meal Request Title'),
        'Lunch & Dinner Split Prep',
      );

      await tester.tap(find.text('Submit 2 Meals (2 Boxes)'));
      await tester.pumpAndSettle();

      expect(store.requests.length, 1);
      final req = store.requests.first;
      expect(req.distinctMealCount, 2);
      expect(req.mealCount, 2);
      expect(
        req.meals[0].items.map((e) => e.name),
        ['Grilled Chicken Breast', 'Tomato Ketchup'],
      );
      expect(
        req.meals[0].items[1].condimentPlacement,
        CondimentPlacement.withinMeal,
      );
      expect(req.meals[1].items.map((e) => e.name), ['Baked Atlantic Salmon']);
    },
  );

  testWidgets(
    'App launches on Home Login Page and supports Customer & Kitchen sign-in',
    (WidgetTester tester) async {
      _useMobilePhoneViewport(tester);
      await tester.pumpWidget(
        const MacroPrepApp(
          bypassMobileGuardForTest: true,
          enableHydration: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Continue as'), findsOneWidget);
      expect(find.text('Customer Sign In'), findsOneWidget);

      // Switch role card to Kitchen
      await tester.tap(find.text('Kitchen'));
      await tester.pumpAndSettle();
      expect(find.text('Kitchen Sign In'), findsOneWidget);

      // Log in as Demo Kitchen
      await tester.scrollUntilVisible(
        find.text('Demo Kitchen'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Demo Kitchen'));
      await tester.pumpAndSettle();

      // Should land in Kitchen dashboard
      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('Pipeline'), findsOneWidget);
    },
  );

  testWidgets('Auth screen lets users sign in via Demo Customer', (
    WidgetTester tester,
  ) async {
    _useMobilePhoneViewport(tester);
    final store = MealPrepStore(
      repository: InMemoryMealPrepRepository(),
      autoSignInDemo: false,
    );
    await tester.pumpWidget(
      MacroPrepApp(
        store: store,
        bypassMobileGuardForTest: true,
        enableHydration: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Customer Sign In'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Demo Customer'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Demo Customer'));
    await tester.pumpAndSettle();

    expect(store.isAuthenticated, isTrue);
    expect(find.text('MacroPrep'), findsOneWidget);
  });

  testWidgets('AI Ops Command Center shows live agents, Q&A, analytics, and events', (
    WidgetTester tester,
  ) async {
    _useMobilePhoneViewport(tester);
    final store = MealPrepStore(
      repository: InMemoryMealPrepRepository(),
      initialRole: AppRole.operations,
    );
    await tester.pumpWidget(
      MacroPrepApp(
        store: store,
        bypassMobileGuardForTest: true,
        enableHydration: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Operations & Marketplace Copilot'), findsOneWidget);
    expect(find.text('Ask Ops Analytics Agent'), findsOneWidget);

    // Ask quick Ops Q&A prompt
    await tester.tap(find.text('GMV & platform fees?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Live GMV is AED '), findsOneWidget);

    // Switch to Analytics tab
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Marketplace Unit Economics'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Partner Kitchen Scorecards'),
      250,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    expect(find.text('Partner Kitchen Scorecards'), findsOneWidget);

    // Switch to Event Log tab
    await tester.tap(find.text('Event Log'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Live Domain Event Stream'), findsOneWidget);

    // Open Phase 2 Cloud & Gemini Config sheet
    await tester.tap(find.byTooltip('Cloud & Gemini Config'));
    await tester.pumpAndSettle();
    expect(find.text('Phase 2: Cloud Sync & Gemini AI Config'), findsOneWidget);
  });
}
