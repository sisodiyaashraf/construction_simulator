# STAGE 18.7.0.1 — PRODUCTION ADMOB CONFIGURATION & CONSENT-GATING VERIFICATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Phase:** Stage 18.7.0.1  
**Status:** PASS — Complete

---

## 1. Files Inspected & Changed

### Inspected
- `pubspec.yaml` (`google_mobile_ads: ^9.3.0`)
- `lib/core/monetization/consent_service.dart`
- `lib/core/monetization/ad_provider.dart`
- `lib/main.dart`

### Changed
- `android/app/build.gradle.kts` (added `debug`, `maybeCreate("profile")`, and `release` `manifestPlaceholders["admobAppId"]` with release guard rejecting missing or test App IDs)
- `android/app/src/main/AndroidManifest.xml` (replaced hardcoded test ID with `${admobAppId}` placeholder)
- `lib/core/monetization/ad_config.dart` (removed silent fallback to `AdConfig.test()` when `ADMOB_PRODUCTION=true`)
- `lib/core/monetization/monetization_service.dart` (added production ID guard in `initialize()`, strict consent-state gating, duplicate-init SDK guard, and `canRequestAdsNow()`)
- `test/stage18_7_0_1_production_and_consent_test.dart` (new)
- `STAGE_18_7_0_1_ADMOB_PRODUCTION_AND_CONSENT_VERIFICATION_REPORT.md` (new)

---

## 2. Debug vs Production App ID Configuration

- **Debug builds:** `android/app/build.gradle.kts` injects Google's official test App ID (`ca-app-pub-3940256099942544~3347511713`) into `${admobAppId}`.
- **Release builds:** Require `-PADMOB_ANDROID_APP_ID=<production-app-id>` (or `ADMOB_ANDROID_APP_ID` env var). Any release Gradle task with a missing, blank, or test App ID throws a `GradleException` at build time.
- **Dart runtime (`AdConfig.fromEnvironment()`):** Defaults to `AdConfig.test()` in dev/tests; when `ADMOB_PRODUCTION=true` is set, missing or test IDs leave `hasValidProductionIds == false` and `MonetizationService.initialize()` disables the SDK with a clear diagnostic (`lastError`) instead of falling back to test IDs or making live ad requests.

---

## 3. Consent-Gating Behavior

- `MonetizationService.initialize()` refreshes UMP consent (`requestConsentUpdate()`) before checking `canRequestAds()`.
- `AdConsentState.unknown`, `pending`, `denied`, or `unavailable` (with `canRequestAds() == false`) blocks SDK initialization and sets `canRequestAdsNow() == false`.
- Failed or timed-out consent requests degrade to `AdConsentState.unavailable` without blocking gameplay and never mark consent as granted.
- Duplicate `initialize()` calls do not re-initialize `AdSdkGateway` once `sdkInitialized == true`.
- `dispose()` blocks post-dispose callbacks and `canRequestAdsNow()`.

---

## 4. Verification Results

- **Focused Monetization Tests (`stage18_7_0_monetization_foundation_test.dart` + `stage18_7_0_1_production_and_consent_test.dart`):** **12/12 passed**
- **`flutter analyze --no-pub`:** **0 errors** (2 pre-existing `unused_local_variable` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`)
- **Full Sequential Suite (`flutter test --no-pub --concurrency=1`):** **458/458 passed** (`All tests passed!`, 0 failed, 0 skipped)
- **Android Manifest / Build Verification:**
  - `.\android\gradlew.bat -p android --no-daemon "-Dorg.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G" processDebugManifest`: **BUILD SUCCESSFUL** (`DEBUG_MANIFEST_OK`)
  - `.\android\gradlew.bat -p android --no-daemon processReleaseManifest -PADMOB_ANDROID_APP_ID=ca-app-pub-1111111111111111~2222222222`: **BUILD SUCCESSFUL** (`RELEASE_MANIFEST_PLACEHOLDER_OK`)
  - `.\android\gradlew.bat -p android --no-daemon processReleaseManifest` (no ID): **Failed as expected** (`Missing or test ADMOB_ANDROID_APP_ID for release build`)

---

## 5. Remaining Limitations

- Full `assembleDebug` APK packaging was not completed earlier due to host Windows paging-file limits with the default `-Xmx8G` Gradle daemon; manifest merging and Flutter debug/release compilation were verified via `processDebugManifest` (`-Xmx2G`) and `processReleaseManifest`.
- No physical-device testing or live AdMob/UMP network verification was performed.
- All protected systems (30 unlocked levels, 5 active vehicles, Level 6 Excavator, disabled `BackhoeLoader`/`CementMixer`, Stages 18.6.1–18.6.5, Stage 18.8 responsive UI, Environment V2.1, asset processor) remain untouched.
