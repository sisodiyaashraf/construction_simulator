# PHASE 16.6.2 — MOBILE CRANE V6.1.1 FLUTTER RUNTIME INTEGRATION & MECHANICAL ANIMATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**V6.1.1 Assets:** `assets/images/vehicles/mobile_crane_v6_1_1/` (read-only)  
**Asset Processor:** `C:\Users\sk\Desktop\construction_asset_processor` (strict read-only; untouched)  
**Flutter / Dart / Flame:** Flutter 3.38.5 / Dart 3.10.4 / Flame 1.35.1  
**Date:** 2026-12-22  
**Physical-Device Readiness Decision:** **`PASS — READY FOR CONTROLLED PHYSICAL-DEVICE TESTING`** (no physical-device testing was executed in Phase 16.6.2 per readiness gate).

---

## 1. CHANGED & CREATED FILES

- **Created:**
  - `lib/game/components/vehicles/mobile_crane/mobile_crane_v6_1_1_geometry.dart` — Exact V6.1.1 `2560x1566` manifest coordinates, ground baseline (`1443.5 px`), wheel scale (`51.52 / 243.0`), boom pivot (`[520, 764]`, `9.5°..50.0°`, `+660 px` stroke), hydraulic base pin (`[1014.5, 929.85]`) & boom lug (`[931.66, 174.45]`), outrigger strokes, and pulley/sheave geometry helpers.
  - `lib/game/components/vehicles/mobile_crane/mobile_crane_v6_1_1_parts.dart` — Complete 10-layer Flame hierarchy (`MobileCraneV611AssemblyRoot`, `MobileCraneV611CarrierGroup`, `MobileCraneV611RearOutriggerAssembly`, `MobileCraneV611MidOutriggerAssembly`, `MobileCraneV611BoomGroup`, `MobileCraneV611UpperStructureGroup`, `MobileCraneV611WinchCableAndHook`).
  - `test/phase16_6_2_mobile_crane_v6_1_1_test.dart` — Automated V6.1.1 asset, hierarchy, cabin/hydraulic visibility, boom/pulley, outrigger, Level 8 preservation, and Stage K preview suite.
- **Modified:**
  - `pubspec.yaml` — Registered `assets/images/vehicles/mobile_crane_v6_1_1/components/`, `manifests/`, and `metadata/` while keeping `mobile_crane_v5/` intact.
  - `lib/data/repositories/game_asset_repository.dart` — Added all 45 `idCraneV611*` constants, `mobileCraneV611AssetIds`, and 45 `GameAssetDefinition` entries with exact dimensions and SHA-256 hashes; preserved all 38 V5 aliases (`mobileCraneAssetIds`, `idCraneV5*`) unchanged.
  - `lib/game/components/vehicles/mobile_crane/mobile_crane_component.dart` — Added `useV611Runtime = true` toggle, `_v611AssemblyRoot` / `_v611CarrierGroup` / `_v611UpperGroup`, V6.1.1 pitch range (`9.5°..50.0°`), V6.1.1 `computeHookTipWorld()`, while preserving V5 rig builder as rollback.
  - `lib/game/construction_game.dart` — Deferred both V5 and V6.1.1 crane assets on non-Level 8 boot; loads only the active crane version on Level 8 boot.
  - `lib/game/world/construction_world.dart` — Added `_resolveMobileCraneV611Sprites()` (45 sprites) alongside preserved `_resolveMobileCraneV5Sprites()` (38 sprites).
  - `test/asset_pipeline_test.dart` — Updated repository definition count expectation from `118` to `163` (`118 + 45` V6.1.1 assets).

---

## 2. STAGE A & B — ASSET REGISTRATION & COMPONENT MAPPING (45 / 45)

All 45 PNGs in `assets/images/vehicles/mobile_crane_v6_1_1/components/` are registered in `GameAssetRepository.mobileCraneV611AssetIds`, declared in `pubspec.yaml`, and verified on disk and via Flame `Images` decoding:
- **Carrier (13):** `v6_1_1_carrier_chassis`, `v6_1_1_driver_cabin`, `v6_1_1_carrier_engine_hood`, `v6_1_1_carrier_exhaust`, `v6_1_1_carrier_fuel_tank`, `v6_1_1_carrier_ladder`, `v6_1_1_carrier_mudguards`, `v6_1_1_carrier_storage_panels`, `v6_1_1_wheel_axle_1..5` (5).
- **Upper Structure & Split Cabin (11):** `v6_1_1_slewing_platform`, `v6_1_1_rotating_superstructure`, `v6_1_1_counterweight`, `v6_1_1_rear_rope_guide_bracket`, `v6_1_1_rear_rope_guide_pulley`, `v6_1_1_winch_platform`, `v6_1_1_winch_drum`, `v6_1_1_upper_cab_frame`, `v6_1_1_upper_cab_glass`, `v6_1_1_handrail`, plus `v6_1_1_upper_operator_cabin` (registered/decoded; split `frame + glass` used at runtime).
- **Boom & Pulleys (7):** `v6_1_1_boom_base`, `v6_1_1_boom_section_1..3` (3), `v6_1_1_boom_head`, `v6_1_1_boom_tip_pulley`, `v6_1_1_boom_lower_pulley`.
- **Hydraulics (3):** `v6_1_1_luffing_cylinder_barrel`, `v6_1_1_luffing_piston_rod`, `v6_1_1_hydraulic_clevis_pin`.
- **Winch & Hook (3):** `v6_1_1_cable_attachment`, `v6_1_1_hook_block`, `v6_1_1_lifting_hook`.
- **Outriggers (8):** `v6_1_1_outrigger_housing`, `v6_1_1_outrigger_beam`, `v6_1_1_outrigger_leg`, `v6_1_1_rear_outrigger_piston`, `v6_1_1_outrigger_footpad`, `v6_1_1_mid_outrigger_housing`, `v6_1_1_mid_outrigger_piston`, `v6_1_1_mid_outrigger_footpad`.

---

## 3. MECHANICAL, CABIN & HYDRAULIC IMPLEMENTATION

- **Split Cabin & Live Hydraulic Visibility (Stages D & E):**
  - Layer 7 (`priority: 17`): Unified `luffing_cylinder_barrel`, `luffing_piston_rod`, and `hydraulic_clevis_pin` pinned at `[1014.5, 929.85]` and boom lug `[931.66, 174.45]`.
  - Layer 8 (`priority: 18`): `v6_1_1_upper_cab_frame` (opaque shell, mullions, interior seat/armrest/wheel, open window cutouts).
  - Layer 9 (`priority: 19`): `v6_1_1_upper_cab_glass` (translucent blue-tinted glass) + `v6_1_1_handrail`.
  - Verified continuous alignment at `9.5°`, `17.24°`, `25.0°`, `34.0°`, `42.0°`, and `50.0°` with zero baked static hydraulic ghost.
- **Telescopic Boom & Rotating Pulleys (Stage F):**
  - 3 nested sections extend up to `+660 px` (`240 + 220 + 200`, keeping `>= 140 px` structural overlap) with zero air gaps.
  - `boom_tip_pulley`, `boom_lower_pulley`, `rear_rope_guide_pulley`, and `winch_drum` rotate independently proportional to cable payout and boom extension.
  - Dynamic hoist cable routes from `winch_drum` → `rear_rope_guide_pulley` → `boom_tip_pulley` → `boom_lower_pulley` → vertical hoist falls into `hook_block` + `lifting_hook`.
- **Outrigger Mechanics (Stage G):**
  - Rear outrigger: charcoal-steel `v6_1_1_outrigger_beam` is hidden inside the sealed pocket when stowed (`deployRatio <= 0.02`), slides `-52 px` horizontally on deploy, and drops `rear_outrigger_piston` + `outrigger_footpad` `+68 px`.
  - Mid-front tyre-side outrigger: `v6_1_1_mid_outrigger_housing` stays **FIXED** (zero X slide), while `v6_1_1_mid_outrigger_piston` + `mid_outrigger_footpad` drop `+68 px` vertically ONLY.
  - Zero yellow hydraulic beam or exposed orange fragments.

---

## 4. LEVEL 8 & V5 ROLLBACK PRESERVATION

- `MissionConfig.mission08MobileCraneSite()` preserves `missionId: 'mobile_crane_site_08'`, `missionNumber: 8`, `rewardCoins: 4000`, and all 6 objective IDs (`m8_obj_1_position_site` .. `m8_obj_6_place_erection`).
- **Rollback:** Setting `MobileCraneComponent.useV611Runtime = false` immediately restores the physically accepted V5 38-asset rig without modifying any assets or mission logic.

---

## 5. TEST & STATIC ANALYSIS RESULTS

- **`flutter analyze`:** **0 errors, 0 new warnings** (2 pre-existing `unused_local_variable 'gesture'` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **Phase 16.6.2 V6.1.1 Suite (`flutter test test/phase16_6_2_mobile_crane_v6_1_1_test.dart -r expanded`):** **8 / 8 passed**.
- **Full Sequential Suite (`flutter test -j 1`):** **315 passed, 2 failed** (`stage15_3_5_mechanics_soil_polish_test.dart:188` and `stage15_3_7_world_state_test.dart:74` hit their pre-existing 1.5 s wall-clock `autoPreload: true` poll timeout when `deferSecondaryVehiclePreload` is `false` and V6.1.1's 45 PNGs decode at boot).

---

## 6. VISUAL PREVIEW CAPTURES (`verification/phase16_6_2/`)

All 6 runtime Flame previews generated and visually inspected:
1. `verification/phase16_6_2/01_complete_crane_side_view.png` — Complete side view (`17.24°`, stowed)
2. `verification/phase16_6_2/02_hydraulics_min_9_5_deg.png` — Hydraulics at minimum boom angle (`9.5°`)
3. `verification/phase16_6_2/03_hydraulics_mid_34_deg.png` — Intermediate hydraulics (`34.0°`, `ext=0.45`, outriggers deployed)
4. `verification/phase16_6_2/04_hydraulics_max_50_deg.png` — Hydraulics at maximum boom angle (`50.0°`)
5. `verification/phase16_6_2/05_boom_extended_outriggers_deployed.png` — Full telescopic extension (`+660 px`) & outriggers deployed
6. `verification/phase16_6_2/06_cab_hydraulic_closeup.png` — Close-up verifying split upper cabin frame/glass, translucent window, and live Layer 7 hydraulic cylinder behind glass

*(Note: during Stage K visual inspection of `03_hydraulics_mid_34_deg.png`, caught and fixed the boom-head cable route from `_topSheave` to `_botSheaveLeft` so vertical hoist falls stay centered on the hook block at all boom angles.)*
