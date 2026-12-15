# Phase 12 — Dump Truck Runtime Integration, Sprite Replacement & Physical Calibration Report

## 1. Executive Summary
Phase 12 replaced the legacy Dump Truck sprites (`assets/images/vehicles/dump_truck/components/`) with the **11 approved lateral sprites** under `assets/images/vehicles/dump_truck/{body,wheels,attachments,details}/`, refactored `DumpTruckComponent` into modular Flame child components (`dump_truck_parts.dart`), calibrated all coordinates, pivots, wheel spacing, ground contact, hoist mechanics, and layering against `assets/images/vehicles/dump_truck/metadata/assembly_pivots.json` (`2720x1530` master space), preserved all gameplay/missions/saves and the benchmark Excavator, verified the visual assembly on physical Android device **RMX5110** (`OVYHIZRSDEHUFQRG`), and achieved clean static analysis and **268/268 passing tests**.

---

## 2. Backup & Legacy Audit
- Timestamped backups created prior to edits under `verification/phase12/backups/20261215_164512/`:
  - `construction_world.dart.bak`
  - `dump_truck_component.dart.bak`
  - `game_asset_repository.dart.bak`
  - `pubspec.yaml.bak`
  - `vehicle_scale_config.dart.bak`
- Legacy asset files in `assets/images/vehicles/dump_truck/components/` were **preserved intact** (not deleted).
- **Recursive legacy-path audit (`Get-ChildItem -Path lib,test -Recurse -Filter *.dart`)**:
  - `lib/`: **0 active runtime references**; only compatibility definition `idDumpTruckPistonRod` remains at `lib/data/repositories/game_asset_repository.dart:454` (`legacy_superseded_by_hoist_cylinder`, unused by `DumpTruckComponent` and `_resolveDumpTruckSprites()`).
  - `test/`: legacy directory existence/manifest checks retained in `test/level4_dump_truck_test.dart:17` and `test/stage17_1b_dumptruck_integration_test.dart:17-23`.
- **Rear bumper exclusion verified**: `rear_bumper` is excluded from `_defaultManifest` and all asset listings (`phase12_dump_truck_integration_test.dart:51-52`).
- **Python processor boundary**: `C:\Users\sk\Desktop\construction_asset_processor` was not modified.

---

## 3. Approved 11-Sprite Asset Inventory (`GameAssetRepository`)
All 11 approved lateral assets are registered and preloaded via `GameAssetRepository`:
1. `idDumpTruckChassis` -> `assets/images/vehicles/dump_truck/body/dump_truck_chassis.png` (`2192x424`)
2. `idDumpTruckCab` -> `assets/images/vehicles/dump_truck/body/dump_truck_cabin.png` (`1284x1742`)
3. `idDumpTruckBed` -> `assets/images/vehicles/dump_truck/body/dump_truck_dump_bed.png` (`2450x899`)
4. `idDumpTruckFrontMudguard` -> `assets/images/vehicles/dump_truck/body/dump_truck_front_mudguard.png` (`1487x1150`)
5. `idDumpTruckRearMudguard` -> `assets/images/vehicles/dump_truck/body/dump_truck_rear_mudguard.png` (`1957x833`)
6. `idDumpTruckFrontWheel` -> `assets/images/vehicles/dump_truck/wheels/dump_truck_front_tyre.png` (`1982x1982`)
7. `idDumpTruckRearWheel` -> `assets/images/vehicles/dump_truck/wheels/dump_truck_rear_tyre.png` (`1982x1982`)
8. `idDumpTruckHydraulicCylinder` -> `assets/images/vehicles/dump_truck/attachments/dump_truck_hoist_cylinder.png` (`417x1796`)
9. `idDumpTruckTailgate` -> `assets/images/vehicles/dump_truck/attachments/dump_truck_tailgate.png` (`753x1572`)
10. `idDumpTruckFuelTank` -> `assets/images/vehicles/dump_truck/details/dump_truck_fuel_tank.png` (`1646x940`)
11. `idDumpTruckExhaustStack` -> `assets/images/vehicles/dump_truck/details/dump_truck_exhaust_stack.png` (`440x1750`)

---

## 4. Files Created & Modified
- **Created**:
  - `lib/game/components/vehicles/dump_truck/dump_truck_parts.dart` — Modular Flame child hierarchy & `DumpTruckGeometrySpec` master-layout conversion (`DumpTruckAssemblyRoot`, `DumpTruckChassisComponent`, `DumpTruckRearMudguardComponent`, `DumpTruckFrontMudguardComponent`, `DumpTruckHoistComponent`, `DumpTruckDetailsComponent`, `DumpTruckCabinComponent`, `DumpTruckDumpBedComponent`, `DumpTruckTailgateComponent`, `DumpTruckWheelComponent`, `DumpTruckFrontWheelComponent`, `DumpTruckRearWheelFrontPositionComponent`, `DumpTruckRearWheelBackPositionComponent`, `DumpTruckCalibrationOverlayComponent`).
  - `test/phase12_dump_truck_integration_test.dart` — 4 integration tests covering approved folders, rear-bumper exclusion, modular child hierarchy & Z-order/anchors, 3-wheel ground contact/separation/independent rotation, and bed/hoist/tailgate synchronized canvas rendering.
  - `verification/phase12/` — backups, test reports, device logcat, and 8 RMX5110 screenshots.
- **Modified**:
  - `lib/game/components/vehicles/dump_truck/dump_truck_component.dart` — Refactored to assemble and drive modular Flame child components, independent wheel angular tracking (`_frontWheelAngleRad`, `_rearFrontWheelAngleRad`, `_rearBackWheelAngleRad`), bed/tailgate/hoist synchronization, `applyResolvedSprites(...)` deferred loader hook, and calibration overlay toggle while preserving all public physics/cargo APIs.
  - `lib/data/repositories/game_asset_repository.dart` — Remapped Dump Truck assets to the 11 approved PNGs, added `dumpTruckAssetIds` + selective `includeAssetIds`/`excludeAssetIds` filtering on `preloadAssets()`.
  - `lib/game/components/vehicles/vehicle_scale_config.dart` — Calibrated `VehicleScaleConfig.dumpTruck` (`renderScale = 0.172`, `componentWidth = 420.0`, `componentHeight = 200.0`, wheel radii `30.681216`, `axleOffsetsX = [-127.108, -58.652, 125.732]`).
  - `lib/game/world/construction_world.dart` — Updated `_resolveDumpTruckSprites()` to resolve only the 11 approved sprites and added `ensureVehicleAssetsReady(...)` for deferred on-demand Dump Truck sprite binding.
  - `lib/game/construction_game.dart` — Added `deferSecondaryVehiclePreload` flag (`false` by default for unit/integration suites; `true` on `ConstructionSimulatorApp` startup when starting non–Mission 4 levels).
  - `lib/main.dart` — Enabled `deferSecondaryVehiclePreload: true` on `ConstructionSimulatorApp`.
  - `test/phase4_3_vehicle_asset_mapping_test.dart`, `test/phase4_4_vehicle_scale_calibration_test.dart`, `test/asset_pipeline_test.dart` — Updated expected asset count/IDs (`50 -> 55` definitions).
  - `test/stage15_3_soil_collection_test.dart` — Passed `deferSecondaryVehiclePreload: true` in the Mission 01 Excavator render test (`line 726`) so startup preloading stays within its 7.5s `world.isReady` pump window while testing real Excavator assets.

---

## 5. Coordinate Calibration, Layering & Mechanical Design
- **Unified Master Scale**: `DumpTruckGeometrySpec.worldScale = 0.172` mapping `2720x1530` master space (`masterOriginX = 1340.0`, `masterGroundY = 1283.0`) directly into `DumpTruckComponent` bottom-center local space without independent sprite stretching.
- **3-Wheel Layout & Separation**:
  - Single `dump_truck_front_tyre.png` (`1982x1982`) on front axle `x = +125.732` (`master 2071.0`), `wheelDiameter = 61.362432` px (`radius = 30.681216` px).
  - Single `dump_truck_rear_tyre.png` (`1982x1982`) reused across both tandem rear axles (`x = -58.652` and `x = -127.108`, `master 999.0` & `601.0`) with `+7.094` px clear tandem air gap, grounded at `y = 0.0`, rotating independently around each wheel's own center.
- **Cabin vs. Front Mudguard Layering Decision**:
  - `dump_truck_cabin.png` (`1284x1742`) already incorporates the dark-grey front wheel arch seen in Master Reference.
  - `dump_truck_front_mudguard.png` (`1487x1150`) is a standalone yellow fender/bumper cutout that double-outlines the arch and occludes boarding steps if shown simultaneously. Both sprites are preloaded cleanly, and `DumpTruckFrontMudguardComponent` is disabled by default (`showExteriorFrontMudguard = false`).
- **Articulated Bed, Tailgate & Telescopic Hoist**:
  - `DumpTruckDumpBedComponent` hinges at `Anchor(0.16, 0.88)` (`master 441.6, 874.7`) rotating up to `0.75 rad` (`~43 deg`) with internal `cargoSoil` fill clipped/rotated inside the bed cavity.
  - `DumpTruckTailgateComponent` mounts as a child of the bed at `Anchor(0.68, 0.10)` (`master 307.2, 408.9`) swinging open smoothly relative to bed elevation (`+bedAngleRad * 1.12`).
  - `DumpTruckHoistComponent` renders source-cropped lower barrel+gland (`y=505..1796`) and upper rod+clevis (`y=0..620`) from `dump_truck_hoist_cylinder.png` along the live vector from lower chassis pin (`master 1582.0, 868.0`) to rotated upper bed pin (`master 1290.0, 860.0`), plus a width-matched metallic extension stage behind the gland collar at high lift angles.

---

## 6. Verification & Physical Device Results
- **`flutter pub get`**: Clean resolution.
- **`flutter analyze`** (`verification/phase12/test_reports/final_analyze.txt`): **0 issues in `lib/`**; 2 pre-existing `unused_local_variable` warnings (`gesture`) in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`.
- **`flutter test -r expanded`** (`verification/phase12/test_reports/final_test.txt`): **268/268 passed in 42s** (0 failures, 0 skipped).
- **Debug APK Build (`flutter build apk --debug`)**: Built cleanly (`46.9s` Gradle task), final APK size **489,658,339 bytes** (`build/app/outputs/flutter-apk/app-debug.apk`).
- **Physical Device (`RMX5110`, Android 16, ADB ID `OVYHIZRSDEHUFQRG`)**:
  - Captured and inspected all 8 Phase 12 screenshots in `verification/phase12/screenshots/`:
    - `01_rest.png`, `02_moving.png`, `03_wheels_rotated.png`, `04_braking.png`, `05_bed_partial.png` (`~19 deg`), `06_bed_full_hoist_tailgate.png` (`~43 deg`), `07_bed_returning_rest.png` (`~20 deg`), `08_calibration_debug.png` (`0 deg` with calibration markers).
  - Observed runtime performance log in `verification/phase12/logs/device_runtime_logcat.txt`: `BufferQueueProducer` **48.44–58.29 fps** with **0 crashes or runtime exceptions**.
  - Final rebuilt `app-debug.apk` (`489,658,339` bytes) also installed (`Performing Streamed Install / Success`) and launched cleanly on `RMX5110`.
