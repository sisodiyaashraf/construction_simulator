# Stage 15.6 — Campaign Gameplay Polish & Full Device Verification

Date: 2026-12-09
Device: RMX5110 (OVYHIZRSDEHUFQRG), Android 16 / API 36, 2392×1080 landscape, density 480
Package: com.example.construction_simulator

## 1. Objective

Complete Stage 15.6 campaign gameplay polish and full physical-device verification of all
three missions on RMX5110, fix the Stage 15.3.6 timing flake deterministically, and pass
analyzer/tests/APK checks without modifying mission requirements, campaign architecture,
or save semantics.

## 2. Code Changes (Stage 15.6)

- `lib/game/world/construction_world.dart` — added `dart:async`, `_readyCompleter`, and
  public `readyFuture`, completed at the end of `onLoad` after all archive hydration and
  mounting. World-owned readiness signal; no semantic gameplay change.
- `lib/game/overlays/mission_card_widget.dart` — short mission titles, two-line best result
  including replay count, 44dp action buttons, larger icon/font. Fixes truncated
  best-result/replay text observed on device.
- `lib/game/overlays/campaign_header_widget.dart` — close target enlarged to 36×32.
- `lib/game/overlays/mission_selection_overlay.dart` — opaque `GestureDetector` wraps the
  modal scrim so taps cannot fall through to world controls beneath.
- No changes to mission configs, requirements, unlock rules, wallet logic, terrain/soil
  systems, or archive schemas. Stage 15.5/15.4 systems preserved.

## 3. Stage 15.3.6 Flake — Root Cause & Fix

The `Dig -> Restart...` test used fixed 60-iteration readiness polling that raced real
async archive hydration under parallel load. Timer-count polling is inherently load
dependent and cannot be made deterministic by raising counts.

Fix: the world now exposes `readyFuture`, completed only after hydration finishes.
Tests await that signal via `pumpUntilWorldReady` (30s hang-guard fail) instead of
guessing pump counts. No timeout was raised and no assertion was weakened.

- `test/support/world_readiness.dart` — new shared deterministic helper.
- `test/stage15_3_6_soil_persistence_test.dart` — uses helper; added slow-hydration
  regression test (1.5s delayed world archive) asserting restored X and initialized archive.
- `test/stage15_5_campaign_progression_test.dart` — mounting uses the same helper.

## 4. Automated Verification

- `flutter analyze` — No issues found (6.2s).
- `flutter test` — 116 passed, 0 failed.
- Previously flaky `Dig -> Restart` test repeated 8/8 passed.
- Focused suites: Stage 15.3.6 readiness, Stage 15.5 campaign progression, Stage 15.4
  excavation mission all pass.

## 5. Physical-Device Verification — Mission 01 Foundation

Verified after a documented in-game RESET WORLD (generation 5):

- Digging outside the excavation zone (X≈0) earned no mission progress.
- Digging inside the zone credited depth/volume and filled the bucket.
- Completed entirely through real dig/haul/dump cycles:
  Depth 101/70, Soil Removed 7500/7000, Soil Disposed 7024/7000.
- Reward: `+500 COINS (TOTAL 500)`; Mission 02 unlocked.

## 6. Physical-Device Verification — Mission 02 Roadside Trench

- Excavated 14813.6, max depth 61.57/55, disposed 9999.99/10000.
- `reward_claimed=true`, `coins_awarded=750`.
- Wallet 1250; transactions `first_complete:foundation_excavation_01:500`,
  `first_complete:roadside_trench_02:750`.
- Completion modal visually confirmed (`preview_m2_modal.jpg`):
  "MISSION COMPLETED", 62/55px, 14814/10000, 10000/10000, `+750 COINS (TOTAL 1250)`,
  `UNLOCKED: MISSION 03`.
- Mission 03 unlocked.

## 7. Physical-Device Verification — Mission 03 Site Clearance

- Briefing confirmed: Excavation X 3700..4900, Depth 75px, Soil 15000,
  Disposal X 5100..5650, Reward 1200 COINS (`preview_m3_sel3.jpg`).
- Excavated 21705.8/15000, max depth 80.96/75, disposed 15017.2/15000.
- `reward_claimed=true`, `coins_awarded=1200`.
- Wallet 2450; third transaction `first_complete:construction_clearance_03:1200`.
- All three entries `completed=true, claimed=true, attempts=1, replays=0`.
- Deposit credit only inside the disposal zone: credited deposits at X≈5643, 5343,
  5324, 5252, 5462; dumps at X≈5080 (edge) and 5876 correctly earned no credit.
- Clean completed HUD confirmed (`preview_m3_relaunch.jpg`): 81/75, 21706/15000,
  15017/15000, COMPLETED (3/3), COINS 2450.

## 8. Zone Isolation & Deposit Credit

- Excavation outside target zones does not credit mission progress.
- Bucket soil is credited (`credited_bucket_soil_volume`) only when released; disposal
  volume increases only for deposits inside the configured disposal zone.
- Out-of-zone dumps (M03 X≈5080 edge, 5876; M01 replay dump at X≈1600 outside
  1180..1680) correctly earned no disposal credit while still emptying the bucket.
- Deposits merge with nearby existing deposits; crediting is based on deposit position
  relative to the zone.

## 9. Rewards & Sequential Unlocks

- Each first completion grants its reward exactly once:
  M01 +500, M02 +750, M03 +1200; wallet total 2450.
- Unlocks are sequential: M02 locked until M01 completed; M03 locked until M02 completed.
- Wallet transactions are append-only `first_complete:<mission_id>` entries; no duplicates.

## 10. Replay Safety (Physical Device)

- Mission 01 replay started via REPLAY → briefing shows Reward `REPLAY (CLAIMED)` and
  START REPLAY button.
- On start: attempts 2, replays 1, completion/reward-claimed/best results preserved,
  wallet unchanged at 2450.
- Replay completed through real gameplay (excavated 11085.6, depth 91.65, disposed 7003):
  completion modal shows `NO DUPLICATE REWARD (TOTAL 2450)`.
- After replay completion: wallet still 2450, exactly 3 transactions, M01 best excavated
  updated (11085.6), best depth/disposed maxima retained (100.9px / 7024.1), M02/M03
  completion, unlocks, and best results untouched.
- M02/M03 cards show REPLAY with `Replays: 0`; code path for their replays is identical
  (verified for M01 by play; M02/M03 replay completion not separately played through —
  see §14).

## 11. Interrupted Migration / Resume (Physical Device)

- During the M01 replay, with excavated 639.6, depth 75.41, bucket 639.59, X 484.3,
  the player left via MISSIONS mid-mission.
- Selection showed M01 as IN PROGRESS with a RESUME button; M02/M03 remained
  COMPLETED + REPLAY.
- RESUME restored the attempt exactly (excavated 639.59, bucket 639.59, X 484.29) —
  no restart, no progress loss.
- Interrupted-mission safety: archives always reflected the in-progress attempt;
  no partial reward was ever granted early.

## 12. Persistence — Background/Resume & Force-Stop/Cold Start

Tested deliberately mid-mission with soil in the bucket (excavated 639.59,
depth 75.408, bucket 639.59, X 484.29, wallet 2450):

- Background (HOME key) → resume via `am start`: all four archives byte-identical in
  the compared fields (mission progress, X, bucket, wallet).
- Force-stop (`am force-stop`) → cold start: archives unchanged; HUD matches
  (`preview_persist_cold.jpg`): Depth 75/70 ✓, Soil Removed 640/7000, bucket 26%,
  X:484, IN PROGRESS (3/3), COINS 2450, terrain pit restored.
- Archive files present after cold start: campaign_state.json, mission_state.json,
  soil_state.json, world_state.json, region_*.bin.

## 13. Mission Selection UI Polish

- All three cards fit landscape without clipping after polish; header shows title,
  completed counter (3/3) and coins (2450).
- Locked missions explain unlock; completed show status/reward and REPLAY;
  in-progress offers RESUME; replay-in-progress shows `Replays: 1`.
- Best results no longer truncate (two-line layout incl. replay count).
- Action buttons are 44dp; modal scrim blocks taps to controls beneath.
- Evidence: `device_stage156_selection_polished.png`, `preview_replay_m1_brief.jpg`.

## 14. Build & Runtime Quality

- `flutter analyze` — No issues found.
- `flutter test` — 116 passed.
- Debug APK: `build/app/outputs/flutter-apk/app-debug.apk`, 502,999,551 bytes,
  SHA-256 `a85248f5749857d50690aa6724cac7ee0acddb4fdad056d467aada1a92867b8d`,
  built 2026-12-09 10:51:06 +0530, installed 10:52:23 +0530, install Success.
- Logcat sweep (last 3000 lines): no FATAL EXCEPTION, no E/flutter errors attributable
  to the game.
- Performance: smooth real-time gameplay on RMX5110 throughout extended play sessions
  (qualitative observation; no FPS instrumentation was added).

## 15. Untested / Limitations

- Mission 02 and Mission 03 replay *completion* was not played through on device;
  replay start/state preservation was verified on M01, and M02/M03 use the identical
  code path covered by automated Stage 15.5 tests (replayCount=1, no duplicate reward).
- No multi-device or emulator verification; single physical device only.
- No performance profiling (FPS/memory) instrumentation; responsiveness observed
  qualitatively only.
- External interruptions (SMS popups, YouTube foregrounding) occurred during testing;
  affected captures were discarded and re-verified after relaunch. They did not affect
  archive integrity.
- Stage 15.6 is marked complete on the strength of: code changes above, analyzer clean,
  116/116 automated tests, all three missions completed on device through real gameplay,
  replay/RESUME/persistence verified on device, clean logcat, and installed debug APK.

## Evidence Files

- `device_stage156_selection_polished.png` — polished selection screen.
- `preview_m2_modal.jpg` — Mission 02 completion modal (+750, total 1250, M03 unlocked).
- `preview_m3_sel3.jpg` — Mission 03 briefing (3700..4900, 75px, 15000, 5100..5650, 1200).
- `preview_m3_relaunch.jpg` — clean completed HUD (3/3, 2450 coins).
- `preview_replay_m1_brief.jpg` — replay briefing (REPLAY (CLAIMED), START REPLAY).
- `preview_replay_complete_try.jpg` — replay completion modal (NO DUPLICATE REWARD).
- `preview_persist_cold.jpg` — cold-start restoration HUD after force-stop.
