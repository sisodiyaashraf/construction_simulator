# PHASE 17.7 — ENVIRONMENT V2.1 RUNTIME GAMEPLAY ACCEPTANCE & REGRESSION REPORT

**Flutter Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor (READ-ONLY):** `C:\Users\sk\Desktop\construction_asset_processor`  
**Preserved Git Rollback Tag:** `pre-phase17-6-env-v2-1` (verified intact)  
**Date:** 2026-12-25  
**Verdict:** **`PASS`** (Headless runtime Canvas acceptance & full regression suite; physical-device testing was not executed in Phase 17.7).

---

## 1. PARALLAX RUNTIME VERIFICATION (7 LAYERS A–G)

- **Layers:** `layer_a` (`0.05`) through `layer_g` (`0.94`), all `3840x1080` (`32:9` aspect ratio preserved, zero texture stretching).
- **Movement & Wrap Continuity:** Verified across slow (`±8 px`), fast (`±180 px`), and long-distance sweeps (`camX = -50,000` to `+50,000`, crossing repeated horizontal tile wraps) in `test/phase17_7_environment_v2_1_acceptance_test.dart`:
  - Adjacent tile edges match within `< 1e-5` (zero visible gaps or seams).
  - Scroll deltas match `step * speedForLayer(layer)` within `< 1e-4` (zero sudden layer jumps or flickering).
  - Depth ordering (`0..6`) and horizon placement (`892 / 1080`) remain stable.

---

## 2. TERRAIN & ENVIRONMENT OBJECT PLACEMENT

- **Terrain Profiles (`TerrainSurfaceProfile.all`):** Tested `foundation_natural_soil`, `roadside_asphalt`, and `clearance_mixed_gravel` across `camX = -4,000` to `+12,000`:
  - Adjacent `TerrainSegment` start/end X and heights match continuously (`cur.startX == prev.endX`, `cur.startHeight == prev.endHeight`).
  - Collision heights (`GameConstants.groundSurfaceY + store.getDepthDeltaAtWorldX(x)`) match visual segment heights within `< 1e-4`.
  - Zero overlapping or floating segments and zero Granite terrain duplicate (`rocks/Granite terrain texture.png` excluded).
- **Object Placement:** Rocks, brick/material piles, and side-view vegetation align flush to `GameConstants.groundSurfaceY` (`bottom == groundY + groundSinkPx`) with deterministic non-overlapping cell placement and correct render priority (`backdrop < terrain < siteProps < vehicle < foreground`).

---

## 3. PERFORMANCE & MEMORY MEASUREMENTS

Measured in `test/phase17_7_environment_v2_1_acceptance_test.dart`:
- **Environment Core Preload (`27` textures):** `1,510 ms` (initial) / `0 ms` on duplicate preload call (zero repeated decoding).
- **First Render Latency:** `14,559 µs` (`14.56 ms`).
- **200-Frame Camera Sweep:** Average `61.3 µs/frame` (`0.06 ms`), Max `878 µs` (`0.88 ms`).
- **Texture Cache Usage:** `cacheKeys = 27` before and after the 200-frame sweep (bounded, zero texture leaks).

---

## 4. AUTOMATED TEST & ANALYZER RESULTS

- **`flutter analyze`:** **0 errors, 0 new warnings** (only the 2 pre-existing `unused_local_variable 'gesture'` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **`flutter test -j 1` (Full Sequential Suite):** **`03:01 +344: All tests passed!`** (`344` passed, `0` failed, `0` skipped — covering asset pipeline, `phase17_6_environment_v2_1_integration_test.dart`, `stage16_0_environment_test.dart`, `phase17_7_environment_v2_1_acceptance_test.dart`, Excavator, Dump Truck, Telehandler, Heavy Haul + Lowboy, Mobile Crane V6.1.5, and all campaign regressions).
- **`flutter test test/phase17_7_environment_v2_1_acceptance_test.dart -r expanded` (after 1-line `renderTree` preview fix):** **4/4 passed**.

---

## 5. VISUAL EVIDENCE INVENTORY (HEADLESS FLUTTER CANVAS)

All 8 runtime Canvas previews generated in `verification/phase17_7/` (distinct from physical-device screenshots):
1. `01_static_complete_environment.png` — Static complete 7-layer environment + foundation terrain.
2. `02_camera_moving_left.png` — Camera moved left (`camX = -1250`).
3. `03_camera_moving_right.png` — Camera moved right (`camX = +1650`).
4. `04_horizontal_wrap.png` — Horizontal wrap at `camX = 9800` with roadside asphalt.
5. `05_terrain_and_soil_connection.png` — Clearance mixed gravel terrain & soil strata alignment.
6. `06_construction_objects_and_vegetation.png` — Grounded rocks, brick piles, and vegetation.
7. `07_excavator_driving_environment.png` — Excavator driving on Environment V2.1.
8. `08_other_vehicles_unaffected.png` — Dump Truck visually unaffected on roadside asphalt.

---

## 6. VERDICT

**`PASS`**
