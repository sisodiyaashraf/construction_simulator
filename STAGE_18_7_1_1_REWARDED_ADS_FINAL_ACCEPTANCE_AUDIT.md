# STAGE 18.7.1.1 — REWARDED ADS FINAL REGRESSION & ACCEPTANCE AUDIT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Phase:** Stage 18.7.1.1 — Final Post-Polish Regression & Acceptance Audit  
**Scope:** Rewarded Ads & Exactly-Once Bonus Coin System (`MissionCompletedOverlay`, `CampaignManager`, `PlayerWallet`, `MonetizationService`, `GoogleMobileAdsGateway`)  
**Status:** **ACCEPTED (PASS)** — Ready for Stage 18.7.2 only when explicitly authorized.

---

## 1. Post-Polish Responsive Fix Summary

After the initial `Row` → `Wrap` / `FittedBox` polish in `lib/game/overlays/mission_completed_overlay.dart`, `stage18_3_gameplay_experience_test.dart` identified a golden regression (`04_mission_completed.png`) and `stage18_7_1_rewarded_ads_bonus_coin_test.dart` identified a `26 px` right `RenderFlex` overflow at `797×360` (`1.5×` text scale) on the bottom action `Row`.

**Final fix applied in `lib/game/overlays/mission_completed_overlay.dart`:**
- Wrapped the bottom action `Row` (`MainAxisAlignment.spaceBetween`) in:
  `FittedBox(fit: BoxFit.scaleDown, child: ConstrainedBox(constraints: BoxConstraints(minWidth: math.max(0.0, maxW - 28.0)), child: Row(...)))`
- Preserved pixel-identical `1280×720` spacing for `04_mission_completed.png` while scaling down cleanly without overflow on `797×360` at `1.5×` text scale.
- Bonus card header/button uses `Wrap` with `FittedBox(fit: BoxFit.scaleDown)` around the `Watch Ad for Bonus Coins` button (`BONUS: +150 COINS`).

---

## 2. Final Analyzer & Full Regression Results (Post-Polish Source)

### `flutter analyze --no-pub`
- **Errors:** `0`
- **Warnings:** `2` (both pre-existing `unused_local_variable` on `gesture` in `test/stage15_2_digging_deformation_test.dart:460:13` and `test/stage15_3_soil_collection_test.dart:703:13`)
- **Stage 18.7.1 / 18.7.1.1 analyzer issues:** `0`

### `flutter test --no-pub --concurrency=1`
- **Targeted regression & Stage 18.7.1 suite:**
  - `test/stage18_3_gameplay_experience_test.dart`: **4/4 passed** (including `04_mission_completed.png` golden check)
  - `test/stage18_7_1_rewarded_ads_bonus_coin_test.dart`: **6/6 passed**
- **Single-invocation full-suite note:**
  - A single continuous `flutter test --no-pub --concurrency=1` invocation across all 90 test files passed 456 tests before hitting a Windows host Dart VM virtual-memory limit (`zone.cc: 96: error: Out of memory`) during the heavy PNG-decoding/rendering tests (`phase17_6_environment_v2_1_integration_test.dart`, `phase16_6_2_mobile_crane_v6_1_1_test.dart`, `phase17_7_environment_v2_1_acceptance_test.dart`).
- **Full-suite `--concurrency=1` verification across 2 equal 45-file batches (all 90 test files):**
  - Batch 1 (45 files, including `phase17_6_environment_v2_1_integration_test.dart` and `phase17_7_environment_v2_1_acceptance_test.dart`): **187/187 passed**, `0` failed, `0` skipped.
  - Batch 2 (45 files, including `phase16_6_2_mobile_crane_v6_1_1_test.dart`, `stage18_7_0_monetization_foundation_test.dart`, `stage18_7_1_rewarded_ads_bonus_coin_test.dart`, `stage18_8_1_responsive_remediation_test.dart`): **277/277 passed**, `0` failed, `0` skipped.
  - **Combined post-polish total:** **464/464 tests passed across all 90 test files**, `0` failures, `0` skipped.

---

## 3. Reward Transaction & Persistence Integrity

Verified across `lib/game/missions/player_wallet.dart`, `lib/game/missions/campaign_manager.dart`, `lib/core/monetization/monetization_service.dart`, `lib/core/monetization/ad_provider.dart`, and `test/stage18_7_1_rewarded_ads_bonus_coin_test.dart`:

1. **Normal mission reward unchanged:** `PlayerWallet.firstCompletionTransactionId` continues to settle normal mission completion coins independently of rewarded ads; all 30 missions remain unlocked with original rewards.
2. **Generation-scoped bonus transaction ID:** `PlayerWallet.rewardedAdBonusTransactionId(missionId, completionGeneration)` scopes each bonus to `(missionId, worldGeneration)`.
3. **Exactly-once & duplicate rejection:** `CampaignManager.hasClaimedRewardedAdBonus` and `PlayerWallet.grantReward` deduplicate by transaction ID; duplicate callbacks, repeated/concurrent button taps, and restart/recovery cannot credit the same bonus twice.
4. **Zero-credit failure paths:** Ad unavailable, load failure, display failure, and dismissal without a verified earned reward (`rewardEarned`) credit `0` bonus coins.
5. **Incomplete mission guard:** Incomplete or failed missions cannot show or claim the rewarded bonus (`Incomplete mission cannot show or claim rewarded bonus` verified in `test/stage18_7_1_rewarded_ads_bonus_coin_test.dart`).
6. **Consent gating:** Ad requests remain gated by `MonetizationService.canRequestAdsNow`.

---

## 4. Visual Responsive Matrix Verification

All 6 required `MissionCompletedOverlay` bonus-card previews were rendered by `test/stage18_7_1_rewarded_ads_bonus_coin_test.dart` and visually inspected with zero overflow, clipping, or truncation:

- `verification/stage18_7_1/completion_bonus_797x360_150pct.png` (`797×360`, `1.5×` text scale)
- `verification/stage18_7_1/completion_bonus_800x400_135pct.png` (`800×400`, `1.35×` text scale)
- `verification/stage18_7_1/completion_bonus_1280x720.png` (`1280×720`)
- `verification/stage18_7_1/completion_bonus_1920x1080.png` (`1920×1080`)
- `verification/stage18_7_1/completion_bonus_2392x1080.png` (`2392×1080`)
- `verification/stage18_7_1/completion_bonus_2560x1600.png` (`2560×1600`)

---

## 5. Protected Systems & Boundaries

- **Asset processor (`C:\Users\sk\Desktop\construction_asset_processor`):** Untouched (read-only).
- **Paused vehicles:** Backhoe Loader and Cement Mixer remain disabled and unassigned (`Protected systems: Backhoe Loader & Cement Mixer remain disabled and unassigned` passed).
- **Campaign:** All 30 levels remain unlocked and playable in any order with original rewards preserved.
- **Stage 18.7.2 (interstitial ads):** Not started.
- **Physical-device testing:** Not performed in this phase (widget/unit/canvas verification only).
