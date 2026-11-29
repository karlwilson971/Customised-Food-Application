# MacroPrep — Customisable Meal Preparation Mobile App (Flutter)

A **mobile-only (iOS & Android)** Flutter application for a customisable meal preparation platform where customers specify the exact foods, portions, and macros they want, and partner **Cloud Kitchens** review each request before accepting (with a price quote & prep ETA) or declining (with a structured reason and note).

## Key Features

### Customer Experience
- **Custom Food & Macro Builder**:
  - Pick from a curated catalog of macro-backed meal-prep ingredients with interactive gram sliders and live calorie/macro calculations (`4 kcal/g` protein, `4 kcal/g` carbs, `9 kcal/g` fat).
  - Add any **custom food item** with explicit portion weight, Protein, Carbs, Fat, category, and preparation notes.
  - Set optional **Target Macro Goals** (or launch from presets like *Lean Cut*, *Clean Bulk*, *Balanced Daily*, and *Low-Carb / Keto*) with a live donut chart and goal adherence bars.
- **Batch & Dietary Controls**:
  - Configure number of identical meal boxes (`1–14`), delivery date, delivery time window, dietary tags (*High Protein*, *Halal*, *Gluten-Free*, *Dairy-Free*, *Vegan*, *Keto*, *Low Sodium*, *Nut-Free*), allergies, and custom kitchen instructions.
- **Live Request Tracking**:
  - Track requests across `Pending Review`, `Accepted`, and `Declined`.
  - View kitchen price quotes, estimated prep times, or decline reasons — and **Revise & Resubmit** declined requests with one tap.

### Cloud Kitchen Experience
- **Incoming Order Queue**:
  - Switch between partner cloud kitchens, monitor pending/accepted/total-box KPIs, search by customer/meal/ingredient, and filter by status.
- **Order Review & Prep Sheet**:
  - High-contrast **Allergy & Dietary Check** banners.
  - Automatic **batch weight calculations** (`per-meal grams × meal count = total prep weight`) for every requested ingredient.
  - Macro verification against the customer's target goals.
- **Accept & Decline Workflows**:
  - **Accept**: Provide a total price quote, estimated prep time (minutes), and an optional chef note.
  - **Decline**: Choose a structured decline reason (e.g., *Key ingredient currently out of stock*, *Macro target infeasible*, *Allergen cross-contamination risk*) plus an optional note/suggestion for the customer.

### Mobile-Only Enforcement
- Locked to portrait mobile orientations (`SystemChrome.setPreferredOrientations`).
- Guarded at runtime by `MobileOnlyGuard` (iOS & Android only; blocks desktop/web execution).
- Configured strictly for `--platforms=android,ios` mobile targets.

## Getting Started

The mobile-only `android/` and `ios/` runners are already generated (Flutter `3.50.1`, Dart `3.14.0`).

```bash
# 1. Fetch packages
flutter pub get

# 2. Run static analysis and unit/widget tests
flutter analyze
flutter test

# 3. Launch on an iOS Simulator, Android Emulator, or connected mobile device
flutter run
```

## Project Structure

```text
lib/
├── main.dart                                  # Mobile-only portrait bootstrap
├── app.dart                                   # MaterialApp, MobileOnlyGuard, role shell
├── theme/app_theme.dart                       # Material 3 culinary/macro theme & SurfaceCard
├── models/
│   ├── macro_nutrients.dart                   # P/C/F/kcal math & scaling
│   ├── food_item.dart                         # FoodItem & FoodTemplate models
│   ├── meal_request.dart                      # MealRequest, KitchenDecision, statuses & tags
│   └── cloud_kitchen.dart                     # Partner CloudKitchen model
├── data/food_catalog.dart                     # Ingredient catalog, macro presets, kitchens
├── state/meal_prep_store.dart                 # ChangeNotifier store & InheritedNotifier scope
├── utils/formatters.dart                      # Date, relative time, weight & currency formatters
├── widgets/
│   ├── mobile_only_guard.dart                 # Enforces iOS/Android mobile-only execution
│   ├── macro_summary_card.dart                # CustomPainter macro donut & target progress bars
│   ├── food_item_tile.dart                    # Food item card with portion controls & batch weight
│   ├── status_badge.dart                      # Pending / Accepted / Declined status pill
│   └── role_switcher_bar.dart                 # Customer <-> Cloud Kitchen quick switcher
└── screens/
    ├── customer/
    │   ├── customer_home_screen.dart          # Requests list, status filters & macro goal presets
    │   ├── create_meal_request_screen.dart    # Custom meal builder & submission form
    │   ├── food_picker_sheets.dart            # Catalog picker & custom food entry sheets
    │   └── customer_request_detail_screen.dart# Order details, kitchen decision & resubmit flow
    └── kitchen/
        ├── kitchen_dashboard_screen.dart      # Cloud kitchen queue, search, KPIs & switcher
        ├── kitchen_review_screen.dart         # Full prep sheet, allergy alerts & accept/decline bar
        └── kitchen_decision_sheets.dart       # Accept quote sheet & decline reason sheet
test/
├── macro_nutrients_test.dart
├── meal_prep_store_test.dart
└── app_flow_test.dart
```
