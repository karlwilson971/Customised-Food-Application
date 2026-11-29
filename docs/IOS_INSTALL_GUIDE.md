# Installing MacroPrep on iPhone (iOS)

MacroPrep is configured as an **iPhone-only** Flutter app (`com.macroprep.macroPrep`, iOS 15.0+) with an automated macOS build in GitHub Actions that produces `MacroPrep-iOS-unsigned.ipa`.

---

## Option A — Install on Your iPhone with Sideloadly (Free Apple ID, No Xcode Needed)

Apple requires every `.ipa` installed on a physical iPhone to be cryptographically signed. **Sideloadly** signs the unsigned `.ipa` using your free personal Apple ID and installs it directly over USB (or Wi-Fi).

1. **Download the `.ipa` from GitHub Actions**
   - Open the repository's **Actions** tab → click the latest **`MacroPrep Mobile Build (Android & iOS)`** run.
   - Scroll to **Artifacts** and download **`macroprep-ios-unsigned-ipa`**.
   - Unzip it to get `MacroPrep-iOS-unsigned.ipa`.
2. **Install via Sideloadly**
   - Download **Sideloadly** (https://sideloadly.io) on your Mac or Windows PC.
   - Connect your iPhone via USB and unlock it (tap **Trust** if prompted).
   - Drag `MacroPrep-iOS-unsigned.ipa` into Sideloadly, enter your Apple ID, and click **Start**.
3. **Trust the App on Your iPhone (First Time Only)**
   - On your iPhone go to **Settings → General → VPN & Device Management** → tap your Apple ID → tap **Trust**.
   - On iOS 16+, also enable **Settings → Privacy & Security → Developer Mode** if prompted.
   - Launch **MacroPrep** from your Home Screen.

> Free Apple ID sideloaded apps stay signed for 7 days and can be refreshed automatically via Sideloadly Wi-Fi refresh or AltStore.

---

## Option B — Distribute to Testers via TestFlight (Apple Developer Account)

When you are ready to share MacroPrep with beta customers and partner kitchens without 7-day refreshes:
1. Enroll in the **Apple Developer Program** (annual membership) and create an App ID for `com.macroprep.macroPrep` in App Store Connect.
2. Add your iOS Distribution certificate (`.p12`), App Store provisioning profile (`.mobileprovision`), and App Store Connect API key to GitHub Actions Secrets.
3. Switch `flutter build ios --release --no-codesign` to `flutter build ipa --release --export-options-plist=ios/ExportOptions.plist` and upload directly to TestFlight via `xcrun altool` or `fastlane pilot`.
