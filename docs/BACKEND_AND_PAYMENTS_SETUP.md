# Connecting Production Backend, Push Notifications & Stripe Payments

MacroPrep is architected with clean adapter seams so you can switch from local persistence & simulated escrow checkout to live production cloud services without rewriting any UI screens.

## 1. Cloud Database & Auth (`MealPrepRepository`)

All state models (`MealRequest`, `KitchenOffer`, `FoodItem`, `CloudKitchen`, `PaymentReceipt`, `UserAccount`, `AppNotification`) already implement full `toJson()` / `fromJson()` serialization.

- **Current default:** `SharedPreferencesMealPrepRepository` in `lib/repositories/meal_prep_repository.dart` (persists across restarts on iOS, Android, and Web preview).
- **To connect Firebase Firestore or Supabase:**
  1. Add `firebase_core`, `cloud_firestore`, `firebase_auth`, `firebase_messaging` (or `supabase_flutter`) to `pubspec.yaml`.
  2. Implement `MealPrepRepository` backed by Firestore collections (`meal_requests`, `cloud_kitchens`, `notifications`, `users`).
  3. Pass your repository instance into `MealPrepStore(repository: FirestoreMealPrepRepository())` in `lib/app.dart`.

## 2. Live Checkout & Escrow (`PaymentGateway`)

- **Current default:** `SimulatedEscrowPaymentGateway` in `lib/services/payment_service.dart`.
- **To connect Stripe + Apple Pay / Google Pay:**
  1. Add `flutter_stripe` to `pubspec.yaml` and configure your Apple Pay merchant ID / Google Pay environment.
  2. Implement `PaymentGateway.authorizeAndCapture(...)` by calling your backend `/create-payment-intent` endpoint and presenting `Stripe.instance.presentPaymentSheet()`.
  3. Pass your `StripePaymentGateway` into `MealPrepStore(paymentGateway: StripePaymentGateway())`.

## 3. External Nutrition Lookup (`NutritionLookupService`)

- Already live out of the box using the public **Open Food Facts API** (`https://world.openfoodfacts.org`) for keyword and EAN/UPC barcode search, with automatic fallback to an offline USDA reference set when offline.
