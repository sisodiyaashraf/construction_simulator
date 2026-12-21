# PHASE 16.5.0 — MOBILE CRANE V5 FLUTTER RUNTIME INTEGRATION REPORT

**FINAL STATUS:** `IMPLEMENTATION COMPLETE — DEVICE READINESS PASS`

---

## 1. Files Modified & Created

### Modified
- `pubspec.yaml` — Replaced the 9 legacy `assets/images/vehicles/mobile_crane/components/*.png` declarations with the V5 directories:
  - `assets/images/vehicles/mobile_crane_v5/components/`
  - `assets/images/vehicles/mobile_crane_v5/manifests/`
  - `assets/images/vehicles/mobile_crane_v5/metadata/`
- `lib/data/repositories/game_asset_repository.dart` — Registered all 38 V5 component asset IDs (`idCraneV5*`), `mobileCraneAssetIds` set (38 IDs), exact dimensions and SHA-256 metadata from `v5_assembly_and_cable_manifest.json`, and updated compatibility aliases (`idCraneChassis` .. `idCraneOutrigger`) to point strictly to V5 assets (zero legacy `mobile_crane` fallback).
- `lib/game/components/vehicles/mobile_crane/mobile_crane_component.dart` — Refactored monolithic canvas drawing into the modular V5 Flame component hierarchy (`MobileCraneV5AssemblyRoot` -> `MobileCraneV5CarrierGroup` + `MobileCraneV5UpperStructureGroup`), added `applyResolvedSprites(...)` / `activeSprites`, matched `computeHookTipWorld()` to V5 boom-head pulley kinematics, and auto-cleared outrigger toggle flags upon reaching limits `0.0` / `1.0`.
- `lib/game/construction_game.dart` — Added `needsMobileCraneAtStart` and excluded `GameAssetRepository.mobileCraneAssetIds` from initial boot preload unless Level 8 / Mobile Crane is active.
- `lib/game/world/construction_world.dart` — Updated `_resolveMobileCraneSprites()` for all 38 `v5_*` sprites, added `VehicleType.mobileCrane` to `ensureVehicleAssetsReady()`, and added `_syncVehicleMountingFor()` so only `mobileCrane` is mounted and rendered when Level 8 is active.
- `lib/game/components/ui/operator_controls_overlay.dart` — Added dedicated `mc_btn_brake` (`BRAKE`) hold button to `_buildMobileCraneControlPads()`.
- `test/level8_mobile_crane_test.dart` — Updated asset bundle directory test from legacy `mobile_crane` to `mobile_crane_v5` (38 PNGs + `v5_assembly_and_cable_manifest.json`).
- `test/asset_pipeline_test.dart` — Updated total registered asset count expectation from `88` to `118` (`88 - 8 + 38 = 118`).

### Created
- `lib/game/components/vehicles/mobile_crane/mobile_crane_v5_geometry.dart` — Manifest-calibrated geometry & pivot constants (`2688×1512` reference canvas, `masterGroundY = 1435.0`, `worldScale = 51.52 / 252.134`).
- `lib/game/components/vehicles/mobile_crane/mobile_crane_v5_parts.dart` — Modular Flame child hierarchy (`MobileCraneV5CarrierGroup`, `MobileCraneV5WheelComponent`, `MobileCraneV5OutriggerAssembly`, `MobileCraneV5UpperStructureGroup`, `MobileCraneV5BoomGroup`, `MobileCraneV5WinchCableAndHook`, `_MobileCraneLuffingStageBridge`).
- `test/phase16_5_0_mobile_crane_v5_test.dart` — Automated V5 asset registration, deferred loading, hierarchy/pivot, kinematics, controls, and offscreen runtime assembly preview tests.
- `verification/phase16_5_0/mobile_crane_v5_runtime_assembly_preview.png` — Flame-rendered runtime assembly preview using the 38 V5 components.

*(Asset processor `C:\Users\sk\Desktop\construction_asset_processor` and frozen Levels 1–7 vehicles/missions were not modified.)*

---

## 2. V5 Assets Registered (`38 / 38`)

All 38 sprites from `assets/images/vehicles/mobile_crane_v5/components/` are registered in `GameAssetRepository.mobileCraneAssetIds`:
- **Carrier (13):** `v5_carrier_chassis.png` (`2082×319`), `v5_driver_cabin.png` (`361×466`), `v5_carrier_engine_hood.png` (`499×175`), `v5_carrier_exhaust.png` (`176×101`), `v5_carrier_fuel_tank.png` (`172×146`), `v5_carrier_ladder.png` (`92×266`), `v5_carrier_mudguards.png` (`1474×123`), `v5_carrier_storage_panels.png` (`77×117`), `v5_wheel_axle_1..5.png` (`266×266` × 5).
- **Upper Structure (8):** `v5_slewing_platform.png` (`400×50`), `v5_rotating_superstructure.png` (`730×385`), `v5_upper_operator_cabin.png` (`378×329`), `v5_counterweight.png` (`277×201`), `v5_counterweight_tray.png` (`347×85`), `v5_superstructure_handrail.png` (`395×141`), `v5_winch_platform.png` (`204×22`), `v5_winch_drum.png` (`165×56`).
- **Telescopic Boom & Pulleys (7):** `v5_boom_base.png` (`1582×277`), `v5_boom_section_1.png` (`316×246`), `v5_boom_section_2.png` (`256×233`), `v5_boom_section_3.png` (`214×222`), `v5_boom_head.png` (`115×293`), `v5_boom_top_pulley.png` (`66×66`), `v5_boom_bottom_pulley.png` (`74×74`).
- **Hydraulics (3):** `v5_luffing_cylinder_barrel.png` (`274×85`), `v5_luffing_piston_rod.png` (`236×48`), `v5_hydraulic_clevis_pin.png` (`67×69`).
- **Winch & Hook (3):** `v5_cable_attachment.png` (`82×38`), `v5_hook_block.png` (`125×171`), `v5_lifting_hook.png` (`74×118`).
- **Outriggers (4):** `v5_outrigger_housing.png` (`96×192`), `v5_outrigger_beam.png` (`249×92`), `v5_outrigger_leg.png` (`71×232`), `v5_outrigger_footpad.png` (`102×42`).

---

## 3. Component Architecture

```text
MobileCraneComponent (PositionComponent, anchor: bottomCenter)
 └── MobileCraneV5AssemblyRoot (anchor: bottomCenter offset [size.x/2, size.y])
      ├── MobileCraneV5CarrierGroup
      │    ├── 2x Far-side MobileCraneV5OutriggerAssembly (rear + mid-front)
      │    ├── v5_carrier_chassis
      │    ├── 2x Near-side MobileCraneV5OutriggerAssembly (rear + mid-front)
      │    ├── Storage panels, ladder, fuel tank, exhaust, engine hood, mudguards, driver cabin
      │    └── 5x MobileCraneV5WheelComponent (v5_wheel_axle_1..5)
      └── MobileCraneV5UpperStructureGroup (mounted at slewing ring [930, 1043])
           ├── v5_slewing_platform
           └── upperDeck (slewing child)
                ├── Counterweight tray, counterweight, rotating superstructure, winch platform, winch drum
                ├── MobileCraneV5BoomGroup (pivoted at heel [548, 741.9])
                │    ├── v5_boom_section_3, section_2, section_1, boom_base
                │    ├── v5_boom_top_pulley, v5_boom_bottom_pulley
                │    └── v5_boom_head
                ├── Luffing cylinder barrel, inner telescoping stage, piston rod, clevis pin
                ├── v5_upper_operator_cabin, v5_superstructure_handrail
                └── MobileCraneV5WinchCableAndHook (dynamic wire rope, cable attachment, hook block, lifting hook)
```

---

## 4. Pivot & Connection Implementation

All positions and pivots derive directly from `v5_assembly_and_cable_manifest.json` and `v5_reference_specification.json`:
- **5 Wheel Axles:** `(609, 1306)`, `(873, 1306)`, `(1350, 1306)`, `(1614, 1306)`, `(2046, 1306)`, `Anchor.center`, tangent to `masterGroundY = 1435.0`.
- **Slewing Pivot:** `(930.0, 1043.0)`.
- **Boom Heel Pivot:** `(548.0, 741.9)` with local heel anchor `(70.0, 85.0)` inside `v5_boom_base`.
- **Luffing Hydraulics:** Turret base pin `(1215.1, 818.3)` connected pin-to-pin to boom-local lug `(969.66, 172.13)` (derotated from `[1525.0, 618.0]`), plus `_MobileCraneLuffingStageBridge` bridging the barrel gland and rod end cleanly above `~30°` elevation so the piston never detaches up to `1.10 rad` (`63°`).
- **Dynamic Wire Rope Route:** Turret exit `(362, 694)` → mid-boom guide → collar guide → top sheave → vertical multi-part hoist drops from top & bottom sheaves to `v5_hook_block` + `v5_lifting_hook`.

---

## 5. Mechanical Systems & Controls Implemented

- **Mechanical Systems:** 5-wheel rotation synchronized with linear travel; independent upper structure slewing without moving carrier/wheels; boom pitch (`0.10..1.10 rad`) with coordinated luffing hydraulics; 3-section telescopic boom extension (`0.0..1.0`, `570 px` ref / `116.5 px` world stroke); winch drum & sheave rotation; dynamic wire rope & vertical hook travel (`30..160 px`); 4 outrigger assemblies with phased beam slide + vertical leg extension + ground footpad landing (`0.0..1.0`) and drive lock (`> 0.5`).
- **Controls (`operator_controls_overlay.dart`):** `mc_btn_reverse`, `mc_btn_forward`, `mc_btn_brake` (newly added hold-to-brake), `mc_btn_stab`, `mc_btn_rot_l`, `mc_btn_rot_r`, `mc_btn_boom_up`, `mc_btn_boom_dn`, `mc_btn_boom_ext`, `mc_btn_boom_ret`, `mc_btn_hook_dn`, `mc_btn_hook_up`, `mc_btn_hook_cargo`.

---

## 6. Level 8 Integration

- Preserved all 6 Level 8 objectives (`m8_obj_1_position_site`, `m8_obj_2_deploy_outriggers`, `m8_obj_3_slew_lower_hook`, `m8_obj_4_attach_load`, `m8_obj_5_transport_beam`, `m8_obj_6_place_erection`), reward (`4000` coins), and campaign unlock flow.
- V5 assets are deferred at boot on Levels 1–7 and preloaded on demand via `ConstructionWorld.ensureVehicleAssetsReady(VehicleType.mobileCrane)`.
- `_syncVehicleMountingFor(VehicleType.mobileCrane)` mounts only `mobileCrane` when Level 8 is active.

---

## 7. Verification Results

- **`flutter pub get`:** Passed.
- **`flutter analyze`:** `0` new errors/warnings (`2` pre-existing unused-variable warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **Targeted Mobile Crane V5 & Level 8 Tests (`flutter test test/phase16_5_0_mobile_crane_v5_test.dart test/level8_mobile_crane_test.dart -r expanded`):** **16/16 passed**.
- **Full Sequential Test Suite (`flutter test -j 1`):** **305 passed, 1 intermittent pre-existing failure** (`test/stage15_3_5_mechanics_soil_polish_test.dart:188`, which passed **12/12** when re-run standalone with `stage15_3_7_world_state_test.dart`).
- **Runtime Assembly Preview:** `verification/phase16_5_0/mobile_crane_v5_runtime_assembly_preview.png` generated and visually verified (all 5 wheels and deployed outrigger footpads contact ground baseline; boom, telescopic sections, luffing hydraulics, wire rope, and hook block align cleanly with zero gaps or stretching).

---

## 8. Remaining Defects & Readiness Decision

- **Remaining Defects:** None blocking V5 runtime or Level 8 integration; physical-device gameplay validation on RMX5110 has not yet been executed in this phase (ready to run next).
- **Physical-Device Readiness Decision:** **`IMPLEMENTATION COMPLETE — DEVICE READINESS PASS`**
