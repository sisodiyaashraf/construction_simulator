# STAGE 20.6A — PREMIUM VEHICLE MAP ICON ASSETS & REAL-TIME MAP TRACKING REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Status:** COMPLETE — PASS (widget/unit verified; not yet re-tested on physical RMX5110 after Stage 20.6A changes)

---

## 1. Five Generated Vehicle Map Icon Assets

All five overhead/plan-view RGBA PNG icons were generated with transparent backgrounds, dark gunmetal/steel details, and construction-yellow/orange silhouettes facing RIGHT (`+X`):

| Vehicle | Runtime Asset (`128×128` RGBA PNG) | High-Res Source (`512×512` RGBA PNG) |
|---|---|---|
| Excavator | `assets/images/ui/map_icons/map_icon_excavator.png` | `verification/stage20_6a/source_512/map_icon_excavator.png` |
| Dump Truck | `assets/images/ui/map_icons/map_icon_dump_truck.png` | `verification/stage20_6a/source_512/map_icon_dump_truck.png` |
| Telehandler | `assets/images/ui/map_icons/map_icon_telehandler.png` | `verification/stage20_6a/source_512/map_icon_telehandler.png` |
| Heavy Haul / Lowboy | `assets/images/ui/map_icons/map_icon_heavy_haul.png` | `verification/stage20_6a/source_512/map_icon_heavy_haul.png` |
| Mobile Crane | `assets/images/ui/map_icons/map_icon_mobile_crane.png` | `verification/stage20_6a/source_512/map_icon_mobile_crane.png` |

Registered in `pubspec.yaml` under `assets/images/ui/map_icons/` and mapped via `VehicleMapIconRegistry` (`lib/game/components/ui/mechanical_console.dart`).

---

## 2. Real-Time Position, Heading & World-to-Map Coordinate Mapping

- **Position Data Source:** `world.vehicleManager.activeVehicleComponent.position.x` (`activeVehicleWorldX`) and `.y` inside `ConstructionGame._publishMapTracking()` (`lib/game/construction_game.dart`), updated every game tick (`update(double dt)`) only when `MapTrackingState` changes (`!=`), avoiding unnecessary UI rebuilds when stationary.
- **Velocity & Heading Data Source:** `VehicleManager.activeVehicleVelocityX` (`lib/game/components/vehicles/vehicle_manager.dart`) reads the active vehicle's live horizontal velocity (`excavator.currentVelocityX`, `dumpTruck.linearVelocity`, `telehandler.linearVelocity`, `heavyHaul.linearVelocity`, `mobileCrane.linearVelocity`). Forward movement (`velocityX > 2.0`) sets `headingRadians = 0.0` (facing right); reverse movement (`velocityX < -2.0`) sets `headingRadians = math.pi` (flipped left); stationary vehicles retain their last valid heading.
  - *Limitation:* Because the game is a 2D side-view simulator without 3D yaw angles, heading reflects horizontal travel direction (`+X` forward vs `-X` reverse).
- **World-to-Map Mapping (`SideViewMiniMap.mapWorldToX`):**
  - `minWorld = math.min(-200.0, math.min(excavationMinX, disposalMinX) - 250.0)`
  - `maxWorld = math.max(2400.0, math.max(excavationMaxX, disposalMaxX) + 250.0)`
  - `norm = ((worldX - minWorld) / (maxWorld - minWorld)).clamp(0.0, 1.0)`
  - `markerX = safePad + norm * (width - safePad * 2.0)`
  - Using fixed mission-scoped bounds prevents the map scale from shifting while driving and clamps markers cleanly at `[safePad, width - safePad]`.
- **Visual Presentation:** `SideViewMiniMap` (`height: 24`, `lib/game/components/ui/mechanical_console.dart`) renders the terrain datum line, excavation/disposal zones, a subtle orange active-position ring, a small orange directional indicator triangle, and the active vehicle's `22×22` overhead `Image.asset` marker (`ValueKey('panel02_vehicle_marker')`), wired in `OperatorControlsOverlayWidget` (`lib/game/components/ui/operator_controls_overlay.dart`) to `game.mapTrackingNotifier` and `game.world.vehicleManager.activeVehicleNotifier`.

---

## 3. Verification & Test Results

- **`flutter analyze --no-pub`:** `0` errors (`2` pre-existing unused-variable warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **`test/stage20_6a_map_icons_tracking_test.dart`:** `5/5` test groups/cases passed covering all 12 required behaviors:
  1. All 5 `128×128` RGBA PNG assets exist on disk and match `VehicleMapIconRegistry`.
  2–6 & 8–9. Live tracking follows `worldX` right/left/stationary, heading flips on reverse and retains on stop, vehicle switches update the icon asset, and mission transitions reset stale heading.
  7. Boundary clamping at extreme negative/positive `worldX`.
  10 & 12. Rendering at `797×360`, `800×400`, `1280×720`, `1920×1080`, `2392×1080 @ 3.0`, and `2560×1600` plus reduced-motion (`disableAnimations: true`).
  11. `disposeSession()` disposes `mapTrackingNotifier` cleanly.
- **Full Sequential Test Suite (`flutter test --no-pub --concurrency=1` across all 106 `test/*_test.dart` files in 2 batches):**
  - Batch 1 (53 files): `221/221` passed.
  - Batch 2 (53 files): `295/295` passed.
  - **Total:** `516/516` passed, `0` failed, `0` skipped.
- **Rendered Previews Inspected (`verification/stage20_6a/`):**
  - `map_excavator_rmx5110.png`
  - `map_dump_truck_rmx5110.png`
  - `map_telehandler_rmx5110.png`
  - `map_heavy_haul_rmx5110.png`
  - `map_mobile_crane_rmx5110.png`

---

## 4. Performance & Remaining Limitations

- `SideViewMiniMap` uses `Image.asset(..., gaplessPlayback: true)` backed by Flutter's `ImageCache` (zero per-frame decoding) and `ValueListenableBuilder<MapTrackingState>` updating only when position/heading/vehicle actually changes.
- Physical RMX5110 verification of Stage 20.6A has not yet been run (pending user approval).
