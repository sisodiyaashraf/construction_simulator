# STAGE 20.6A.1 — REALISTIC SIDE-VIEW VEHICLE MAP MARKERS & MODERN SIDE-VIEW MAP REDESIGN REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Status:** COMPLETE — PASS (widget/unit verified; physical-device verification not performed in this stage)

---

## 1. Replaced Side-View Vehicle Marker Assets

All five overhead markers were replaced with **2D orthographic side-view** transparent RGBA PNGs facing RIGHT (`+X`), modeled on the five actual game vehicles verified in Stage 20.5 screenshots (`03_briefing_lvl1.png`, `08_dump_truck_active.png`, `09_telehandler_hud.png`, `11_heavy_haul_hud.png`, `13_mobile_crane_hud.png`) with a unified ground contact baseline (`y = 432 / 512`, `84.375%`):

| Vehicle | Runtime Asset (`128×128` RGBA PNG) | High-Res Source (`512×512` RGBA PNG) |
|---|---|---|
| Excavator | `assets/images/ui/map_icons/map_icon_excavator.png` | `verification/stage20_6a/source_512/map_icon_excavator.png` |
| Dump Truck | `assets/images/ui/map_icons/map_icon_dump_truck.png` | `verification/stage20_6a/source_512/map_icon_dump_truck.png` |
| Telehandler | `assets/images/ui/map_icons/map_icon_telehandler.png` | `verification/stage20_6a/source_512/map_icon_telehandler.png` |
| Heavy Haul / Lowboy | `assets/images/ui/map_icons/map_icon_heavy_haul.png` | `verification/stage20_6a/source_512/map_icon_heavy_haul.png` |
| Mobile Crane | `assets/images/ui/map_icons/map_icon_mobile_crane.png` | `verification/stage20_6a/source_512/map_icon_mobile_crane.png` |

---

## 2. Modern Side-View Map Redesign (`SideViewMiniMap`)

- **Real Terrain Profile Sampling (`lib/game/construction_game.dart`):**
  - `ConstructionGame._sampleMissionTerrainProfile(MissionConfig)` samples `world.terrain.getGroundHeightAt(wx) - baseGroundY` across `48` evenly spaced points spanning the mission's world bounds, refreshing only when `missionId` or `modifiedTerrainSamples` changes.
- **Side-View Instrumentation Presentation (`lib/game/components/ui/mechanical_console.dart`):**
  - `SideViewMiniMap` (`height: 32`, `iconSize: 26.0`) renders:
    - Matte charcoal sky (`#0E131A`) with restrained vertical technical grid ticks and hairline steel border.
    - Real ground surface polyline (`terrainProfileOffsets`) over a two-tone soil/bedrock cross-section (`#28211B` topsoil, `#1A1E26` subsoil).
    - Orange excavation zone and green disposal/destination zone anchored along the ground profile.
    - Grounded side-view vehicle marker (`top: localGroundY - iconSize * (432 / 512)`), subtle orange ground-contact bar, and small directional arrow ahead of the vehicle (no circular badge).

---

## 3. Visual & Responsive Verification

- **5-Vehicle RMX5110 Previews (`verification/stage20_6a/`):**
  - `map_excavator_rmx5110.png`
  - `map_dump_truck_rmx5110.png`
  - `map_telehandler_rmx5110.png`
  - `map_heavy_haul_rmx5110.png`
  - `map_mobile_crane_rmx5110.png`
- **6-Resolution Responsive Previews (`verification/stage20_6a/`):**
  - `res_797x360.png`, `res_800x400.png`, `res_1280x720.png`, `res_1920x1080.png`, `res_rmx5110_2392x1080.png`, `res_2560x1600.png` — all passed with zero `RenderFlex` overflows or overlaps.

---

## 4. Automated Verification

- **`flutter analyze --no-pub`:** `0` errors (`2` pre-existing unused-variable warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **`flutter test --no-pub --concurrency=1` across all 106 `test/*_test.dart` files (2 batches):**
  - Batch 1 (53 files): `221/221` passed.
  - Batch 2 (53 files): `295/295` passed.
  - **Total:** `516/516` passed, `0` failed, `0` skipped.

---

## 5. Changed Files & Known Limitations

- **Changed Production Files:** `lib/game/construction_game.dart`, `lib/game/components/ui/mechanical_console.dart`, `lib/game/components/ui/operator_controls_overlay.dart`.
- **Changed Assets & Tests:** `assets/images/ui/map_icons/map_icon_*.png`, `test/stage20_6a_map_icons_tracking_test.dart`, plus updated Stage 18.2.1/18.3/18.4 golden previews.
- **Known Limitations:** Physical-device verification on RMX5110 was **not performed** in Stage 20.6A.1. Terrain profile sampling uses 48 points across the mission bounds, so very narrow micro-trenches are smoothed at mini-map scale.
