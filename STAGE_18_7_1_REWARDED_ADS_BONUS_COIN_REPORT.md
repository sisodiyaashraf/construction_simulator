# STAGE 18.7.1 — REWARDED ADS & EXACTLY-ONCE BONUS COIN SYSTEM REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Phase:** Stage 18.7.1  
**Status:** PASS — Complete (Interstitial ads not implemented; stopped before Stage 18.7.2)

---

## 1. Architecture & Files Changed

Built directly on the Stage 18.7.0 / 18.7.0.1 AdMob & UMP foundation:
- **`lib/core/monetization/ad_provider.dart`:** Implemented `RewardedAd.load(...)`, `FullScreenContentCallback` (dismissal/failure disposal), and `ad.show(onUserEarnedReward: ...)` in `GoogleMobileAdsGateway`, plus deterministic `showRewardedAd` / `onShowRewarded` support in `MockAdSdkGateway`.
- **`lib/core/monetization/monetization_service.dart`:** Added `showRewardedBonusAd(...)` (`defaultRewardedBonusCoins = 150`) with consent pre-check (`canRequestAdsNow()`), single-flight `_rewardedFlowInProgress` guard, disposal safety, and idempotent transaction verification (`claimRewardTransaction`).
- **`lib/game/missions/player_wallet.dart`:** Added `PlayerWallet.rewardedAdBonusTransactionId(missionId, completionGeneration)` = `'rewarded_ad_bonus:$missionId:$completionGeneration'`.
- **`lib/game/missions/campaign_manager.dart`:** Exposed `worldGeneration`, `hasClaimedRewardedAdBonus(txId)`, and `grantRewardedAdBonus(...)` using `PlayerWallet.grantReward(...)` + `queueCampaignCheckpoint(force: true)` so bonus coins persist in `CampaignArchive` independently of `first_complete:$missionId`.
- **`lib/game/construction_game.dart` & `lib/main.dart`:** Added optional `MonetizationService? monetizationService` to `ConstructionGame` (wired in `main.dart`).
- **`lib/game/overlays/mission_completed_overlay.dart`:** Converted to `StatefulWidget` and added the optional `Watch Ad for Bonus Coins` card (`BONUS: +150 COINS`), displaying loading (`LOADING...`), unavailable/dismissed feedback, and `CLAIMED` state without ever blocking `CAMPAIGN`, `HOME`, or `REPLAY`.
- **`test/stage18_7_1_rewarded_ads_bonus_coin_test.dart`:** Added 5 comprehensive unit & responsive widget tests.

---

## 2. Bonus Economy & Exactly-Once Transaction Design

- **Bonus Amount:** Fixed **+150 COINS** (`MonetizationService.defaultRewardedBonusCoins`), meaningful for early missions (Mission 1 = 500 coins) without distorting higher-tier rewards (Mission 7 = 3500 coins).
- **Normal Reward Preservation:** Normal mission completion still settles via `first_complete:$missionId` in `CampaignManager.onMissionCompleted(...)` with all original reward amounts unchanged.
- **Idempotency:** Each completed mission instance is keyed by `rewarded_ad_bonus:$missionId:$worldGeneration` and persisted in `PlayerWallet.transactions` via `CampaignArchive`. Duplicate callbacks, concurrent taps (`_rewardedFlowInProgress`), dismissals without `onUserEarnedReward`, load/display failures, and post-restart retries all credit zero duplicate coins.

---

## 3. Verification Results

- **Focused Stage 18.7.1 Tests (`test/stage18_7_1_rewarded_ads_bonus_coin_test.dart`):** **5/5 passed** (re-verified alongside `stage18_3_gameplay_experience_test.dart` and `stage18_2_1_visual_preview_test.dart`: **10/10 passed** after the `Wrap` layout polish).
- **`flutter analyze --no-pub`:** **0 errors** (2 pre-existing `unused_local_variable` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **Full Sequential Suite (`flutter test --no-pub --concurrency=1`):** **463/463 passed** (`All tests passed!`, 0 failed, 0 skipped) prior to the 1-widget `Row`→`Wrap` polish in `mission_completed_overlay.dart`, after which all 10 affected completion/UI/visual tests (`stage18_7_1`, `stage18_3`, `stage18_2_1`) passed.
- **Responsive Screenshots Inspected (`verification/stage18_7_1/`):**
  - `completion_bonus_797x360.png` (`797×360`, DPR `3.0×`, `1.35×` text)
  - `completion_bonus_1280x720.png` (`1280×720`, DPR `1.5×`, `1.0×` text)
  - `completion_bonus_2560x1600.png` (`2560×1600`, DPR `2.0×`, `1.35×` text)
  - Also verified `800×400`, `1920×1080`, and `2392×1080` in the matrix loop with zero exceptions.

---

## 4. Remaining Limitations & Protected Systems

- No physical-device testing or live AdMob rewarded-ad fill/display was performed; all tests used `MockAdConsentGateway` and `MockAdSdkGateway`.
- All 30 campaign levels remain unlocked and selectable; all 5 active vehicles, Level 6 Excavator, disabled `BackhoeLoader`/`CementMixer`, and asset processor remain untouched.
