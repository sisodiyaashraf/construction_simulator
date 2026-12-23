# PHASE 16.6.2.1 — MOBILE CRANE V6.1.1 STARTUP PERFORMANCE & FULL TEST REGRESSION STABILIZATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor:** `C:\Users\sk\Desktop\construction_asset_processor` (strict read-only; untouched)  
**Flutter / Dart / Flame:** Flutter 3.38.5 / Dart 3.10.4 / Flame 1.35.1  
**Date:** 2026-12-22  
**Final Physical-Device Readiness Decision:** **`PASS — READY FOR CONTROLLED PHYSICAL-DEVICE TESTING`** (no physical-device testing was executed in Phase 16.6.2.1).

---

## 1. ROOT CAUSE OF BOTH FAILURES (`stage15_3_5` & `stage15_3_7`)

Both failures (`test/stage15_3_5_mechanics_soil_polish_test.dart:188` and `test/stage15_3_7_world_state_test.dart:74`) were caused by **unnecessary startup decoding of the 45 Level 8 Mobile Crane V6.1.1 PNGs**:

1. `stage15_3_5` and `stage15_3_7` instantiate `ConstructionGame(autoPreload: true)` without overriding `deferSecondaryVehiclePreload` (which defaults to `false` so legacy Dump Truck / Telehandler tests still preload those vehicles).
2. In Phase 16.6.2, `needsMobileCraneAtStart` in `lib/game/construction_game.dart` was gated on `!deferSecondaryVehiclePreload || ...`. As a result, when `deferSecondaryVehiclePreload` was `false` on Level 1 / Excavator-soil tests, `ConstructionGame.onLoad()` decoded **all 45 V6.1.1 high-resolution PNGs** upfront (`124` total images decoded at boot).
3. That extra V6.1.1 image decoding pushed `game.onLoad()` past the `150 * 10ms` (`1.5 s`) wall-clock `game.world.isReady` polling loop in both tests.

---

## 2. EXACT CHANGES MADE

- **`lib/game/construction_game.dart`:**
  - Kept `deferSecondaryVehiclePreload = false` default (preserving Dump Truck & Telehandler preload compatibility for `phase12_dump_truck_integration_test.dart`, `phase4_3_vehicle_asset_mapping_test.dart`, and `phase4_end_to_end_audit_test.dart`).
  - Changed `needsMobileCraneAtStart` so Mobile Crane assets (both V6.1.1 and V5 rollback) are **only** preloaded at startup when Level 8 or `mobileCrane` is actually active (`savedMissionId.contains('08') || savedMissionId.contains('mobile_crane') || savedVehicle == 'mobileCrane' || world.missionManager.config.missionNumber == 8`). On Levels 1–7, Mobile Crane V6.1.1 assets remain strictly deferred until `ConstructionWorld.ensureVehicleAssetsReady(VehicleType.mobileCrane)` is called.
- **`test/phase16_6_2_mobile_crane_v6_1_1_test.dart`:**
  - Added startup registration, startup decode, Level 8 on-demand decode, and duplicate-cache-reuse telemetry assertions (`PERF_METRICS`).

No PNGs, Level 7 gameplay, Level 8 objectives, rewards, or V5 rollback aliases were altered.

---

## 3. STARTUP PERFORMANCE & CACHING MEASUREMENTS

Measured directly in `test/phase16_6_2_mobile_crane_v6_1_1_test.dart` (`PERF_METRICS regMs=0 startupMs=729 startupDecoded=79 v611OnDemandMs=125 v611Decoded=45 dupAfterSecondCall=0`):

| Metric | Before Fix (V6.1.1 decoded at startup) | After Fix (V6.1.1 deferred to Level 8) |
|---|---|---|
| Asset repository registration time (`163` defs) | `0 ms` (`< 1 ms`) | `0 ms` (`< 1 ms`) |
| Initial startup decode time (`autoPreload: true`) | `> 1,500 ms` (timed out `stage15_3_5` & `stage15_3_7`) | **`729 ms`** |
| Images decoded at non-Level 8 startup | `124` (included all 45 V6.1.1 PNGs) | **`79`** (`0` V6.1.1 / `0` V5 PNGs) |
| V6.1.1 on-demand load time when Level 8 entered | N/A (already decoded) | **`125 ms`** |
| V6.1.1 images decoded on demand | `0` | **`45`** |
| Duplicate decodes on second `ensureVehicleAssetsReady` call | `0` | **`0`** (100% cache hit) |

---

## 4. TEST & STATIC ANALYSIS RESULTS

### A. Four Targeted Suites (`flutter test -j 1 test/asset_pipeline_test.dart test/phase16_6_2_mobile_crane_v6_1_1_test.dart test/stage15_3_5_mechanics_soil_polish_test.dart test/stage15_3_7_world_state_test.dart -r expanded`)
- **Result:** **36 / 36 passed** (`0` failed, `0` skipped), plus **47 / 47 passed** including `phase12_dump_truck_integration_test.dart` and `phase4_3_vehicle_asset_mapping_test.dart`.
- Both `stage15_3_5_mechanics_soil_polish_test.dart` (`:188`) and `stage15_3_7_world_state_test.dart` (`:74`) passed cleanly within their original `1.5 s` polling loops without weakening any assertions or timeouts.

### B. Full Sequential Suite (`flutter test -j 1`)
- **Result:** **`02:12 +318: All tests passed!`** (`318` passed, `0` failed, `0` skipped).

### C. Static Analysis (`flutter analyze`)
- **Result:** **0 errors, 0 new warnings** (only the 2 pre-existing `unused_local_variable 'gesture'` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).

---

## 5. V6.1.1 VISUAL REGRESSION & V5 PRESERVATION

- Re-ran all 6 V6.1.1 visual preview captures in `verification/phase16_6_2/` (`01_complete_crane_side_view.png` through `06_cab_hydraulic_closeup.png`) via `phase16_6_2_mobile_crane_v6_1_1_test.dart` (`9 / 9` passed) with zero missing components, zero cabin/hydraulic defects, zero pulley/outrigger issues, and intact cache reuse.
- V5 rollback (`GameAssetRepository.mobileCraneAssetIds` = 38 assets, `MobileCraneComponent.useV611Runtime = false` toggle) remains 100% preserved.

---

## 6. FINAL PHYSICAL-DEVICE READINESS DECISION

**`PASS — READY FOR CONTROLLED PHYSICAL-DEVICE TESTING`**
