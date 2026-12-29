# STAGE 18.7.2 — LIMITED INTERSTITIAL ADS & SAFE PLACEMENT IMPLEMENTATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Phase:** Stage 18.7.2 — Limited Interstitial Ads & Safe Placement  
**Status:** **COMPLETE (PASS)** — Stopped after Stage 18.7.2 pending review.

---

## 1. Architecture & Changed Files

All interstitial behavior builds directly on the existing Stage 18.7.0–18.7.1 monetization and campaign-persistence architecture without introducing a separate ad framework:

1. `lib/core/monetization/ad_provider.dart`
   - Added `InterstitialAdResult` (`shown`, `dismissed`, `errorMessage`).
   - Added `Future<InterstitialAdResult> showInterstitialAd()` to `AdSdkGateway`.
   - Implemented `GoogleMobileAdsGateway.preloadInterstitialAd` (`InterstitialAd.load` with `AdRequest(nonPersonalizedAds: nonPersonalizedOnly)`, 15s timeout, `_disposed` guard) and `GoogleMobileAdsGateway.showInterstitialAd` (`FullScreenContentCallback` handling `onAdDismissedFullScreenContent`, `onAdFailedToShowFullScreenContent`, and `ad.dispose()`).
   - Updated `MockAdSdkGateway` with deterministic `interstitialShowCalls`, `interstitialShowResult`, and `onShowInterstitial`.
2. `lib/core/monetization/monetization_service.dart`
   - Added injectable `clock` (defaulting to `DateTime.now`) for deterministic cooldown and clock-rollback verification.
   - Added persistent frequency-cap state (`completedMissionsSinceLastInterstitial`, `lastInterstitialShownAt`, `lastCountedCompletionTxId`, `lastDisplayedCompletionTxId`) with `exportInterstitialState()`, `restoreInterstitialState(...)`, and `onInterstitialStateChanged`.
   - Added `recordEligibleMissionCompleted(String completionInstanceId)` (deduplicated by `completionInstanceId`).
   - Added `maybeShowInterstitialAfterCompletion(...)` enforcing mission completion, non-active-gameplay, no-consecutive-fullscreen-ad (`!rewardedAdShownForCompletion`), duplicate-display prevention, 1-per-3-missions cap, 3-minute cooldown + clock-rollback guard, and `canRequestAdsNow()`.
3. `lib/game/missions/campaign_archive.dart`
   - Added optional `interstitialState` (`'interstitial_state'`) to `CampaignSnapshot` inside the FNV-1a checksummed payload, preserving backward compatibility with existing snapshots.
4. `lib/game/missions/campaign_manager.dart`
   - Added `completionInstanceIdFor(missionId)`, `interstitialStateProvider`, `onInterstitialStateRestored`, and `onEligibleMissionCompleted`.
   - Invokes `onEligibleMissionCompleted` at the end of `onMissionCompleted` after normal mission reward settlement and before `queueCampaignCheckpoint(force: true)`.
   - Restores `interstitialState` in `restoreFromArchives(...)`.
5. `lib/game/construction_game.dart`
   - Wired `CampaignManager` and `MonetizationService` persistence callbacks when `monetizationService != null`.
6. `lib/game/overlays/mission_completed_overlay.dart`
   - Added `_continueWithOptionalInterstitial(...)` on the post-completion exit actions (`MISSIONS`, `REPLAY`, `HOME`, `CONTINUE`) with `_isExitingWithInterstitial` concurrency lock and `_watchedRewardedAdThisCompletion` consecutive-fullscreen-ad guard.
7. `test/stage18_7_2_interstitial_ads_test.dart`
   - Added all 17 required behavioral/integration tests, 6 responsive resolution previews (`verification/stage18_7_2/*.png`), and protected-system checks.

---

## 2. Exact Frequency-Cap & Cooldown Implementation

- **Cap:** `AdConfig.interstitialEveryNCompletedMissions = 3` (`completedMissionsSinceLastInterstitial >= 3`).
- **Cooldown:** `AdConfig.interstitialCooldown = const Duration(minutes: 3)` checked via `_isCooldownSatisfied(DateTime now)`:
  - Computes `elapsed = now.toUtc().difference(last.toUtc())`.
  - If `elapsed.isNegative` (clock rollback) or `elapsed < config.interstitialCooldown`, returns `false` (fail-safe block).
- **Consumption & Cooldown Start:** `completedMissionsSinceLastInterstitial` is reset to `0`, `_lastInterstitialShownAt` is set to `_clock()`, and `_lastDisplayedCompletionTxId` is recorded **only** when `result.shown == true`. Load failures, unavailability, consent denial, and display failures leave both the completion counter and cooldown untouched.
- **Persistence:** `CampaignSnapshot` persists `interstitial_state` (`completed_missions`, `last_shown_epoch_ms`, `last_counted_tx_id`, `last_displayed_tx_id`) via `CampaignArchiveBackend` with FNV-1a checksum validation, surviving app restarts.

---

## 3. Consent & Production Configuration

- `AdConfig.test()` uses official Google test interstitial ID `ca-app-pub-3940256099942544/1033173712`.
- `AdConfig.fromEnvironment()` requires `ADMOB_PRODUCTION=true` and explicit `ADMOB_INTERSTITIAL_UNIT_ID` (`hasValidProductionIds` rejects empty or test IDs).
- `MonetizationService.maybeShowInterstitialAfterCompletion` checks `await canRequestAdsNow()` before calling `preloadInterstitialAd`, passing `nonPersonalizedOnly: snapshot.nonPersonalizedOnly`.
- `GoogleMobileAdsGateway` follows the `google_mobile_ads` `^9.3.0` Flutter API (`InterstitialAd.load`, `InterstitialAdLoadCallback`, `FullScreenContentCallback`, and `ad.dispose()` on dismiss, failure, and service disposal).

---

## 4. Rewarded-Ad Coexistence & Safe Placement

- Normal mission rewards (`PlayerWallet.firstCompletionTransactionId`) and optional `+150` rewarded bonus coins (`PlayerWallet.rewardedAdBonusTransactionId`) remain completely unchanged.
- Interstitials are never triggered during active gameplay, pause, loading, briefing, failure, or objective HUD screens.
- If the player watched a rewarded ad on the completion overlay (`_watchedRewardedAdThisCompletion == true`), the interstitial is skipped on exit to avoid consecutive fullscreen ads.
- Rapid double-taps on exit buttons are guarded by `_isExitingWithInterstitial` and `_interstitialFlowInProgress`.

---

## 5. Responsive Verification

All 6 required landscape configurations were rendered with `MissionCompletedOverlayWidget` and visually inspected with zero overflow, zero clipping, and `tester.takeException() == null`:

- `verification/stage18_7_2/interstitial_flow_797x360_150pct.png` (`797×360`, `1.5×` text scale)
- `verification/stage18_7_2/interstitial_flow_800x400_135pct.png` (`800×400`, `1.35×` text scale)
- `verification/stage18_7_2/interstitial_flow_1280x720.png` (`1280×720`)
- `verification/stage18_7_2/interstitial_flow_1920x1080.png` (`1920×1080`)
- `verification/stage18_7_2/interstitial_flow_2392x1080.png` (`2392×1080`)
- `verification/stage18_7_2/interstitial_flow_2560x1600.png` (`2560×1600`)

---

## 6. Focused, Analyzer & Full Regression Results

- **Focused Stage 18.7.2 suite (`test/stage18_7_2_interstitial_ads_test.dart`):** **7/7 passed** (`0` failed, `0` skipped).
- **`flutter analyze --no-pub`:** **0 errors**, `2` pre-existing `unused_local_variable` warnings (`gesture` in `test/stage15_2_digging_deformation_test.dart:460:13` and `test/stage15_3_soil_collection_test.dart:703:13`).
- **Full sequential test suite (`--concurrency=1` across all 91 test files in two batches to avoid the documented Windows Dart VM virtual-memory limit during heavy PNG-rendering tests):**
  - Batch 1 (46 files): **189/189 passed**, `0` failed, `0` skipped.
  - Batch 2 (45 files): **282/282 passed**, `0` failed, `0` skipped.
  - **Combined total:** **471/471 tests passed across all 91 test files**, `0` failures, `0` skipped.

---

## 7. Protected Systems & Remaining Limitations

- **Protected systems:** All 30 campaign levels remain unlocked and selectable; Backhoe Loader and Cement Mixer remain disabled/unassigned; asset processor (`C:\Users\sk\Desktop\construction_asset_processor`) was not accessed or modified.
- **Limitations:** No physical-device testing was performed in Stage 18.7.2; all ad-SDK paths were verified with `MockAdSdkGateway` and `MockAdConsentGateway` using test IDs only. Stage 18.7.3 has not been started.
