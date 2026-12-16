# Phase 12.2 — Dump Truck Four-Part Replacement & Runtime Integration Report

## 1. Transferred Asset Paths & SHA-256 Verification
All 4 approved replacement PNGs were copied unmodified from `C:\Users\sk\Desktop\construction_asset_processor\output\prepared_sprites\dump_truck\replacement_parts\` (without modifying the Python processor project) into `assets/images/vehicles/dump_truck/details/` and verified via matching SHA-256 checksums:

| Component | Destination Path | Dimensions | SHA-256 Match |
|---|---|---|---|
| Front mudguard | `assets/images/vehicles/dump_truck/details/dump_truck_front_mudguard.png` | `531 x 467` | `d8fc5fa45a9bcd92d0b4c2d51d7bf81af3256ba2563e54491ee9901d968fc505` (`True`) |
| Rear tandem mudguard | `assets/images/vehicles/dump_truck/details/dump_truck_rear_tandem_mudguard.png` | `886 x 332` | `116fa9dc59cbffd9b27d970a02c4ddc5a7da9c7478ef52f3162da435cd5538d0` (`True`) |
| Exhaust stack | `assets/images/vehicles/dump_truck/details/dump_truck_exhaust_stack.png` | `187 x 614` | `64440168557f1c0fe1b84bd585d04f3f49f664c073a34270896d4b33197ab633` (`True`) |
| Fuel tank | `assets/images/vehicles/dump_truck/details/dump_truck_fuel_tank.png` | `543 x 309` | `12b8ec2170e9944d306a672bba13e1d611d206e0425688ad29ca03dc91cf6041` (`True`) |

- **Backups**: Pre-transfer assets and Dart files backed up under `verification/phase12_2/backups/assets/` and `verification/phase12_2/backups/dart/`.
- **Legacy assets preserved**: `body/dump_truck_front_mudguard.png` and `body/dump_truck_rear_mudguard.png` remain on disk untouched while inactive in `_defaultManifest`.

---

## 2. Old-to-New Asset Registration & Modified Files
- `lib/data/repositories/game_asset_repository.dart`:
  - Remapped `idDumpTruckFrontMudguard`, `idDumpTruckRearMudguard` (+ alias `idDumpTruckRearTandemMudguard`), `idDumpTruckFuelTank`, and `idDumpTruckExhaustStack` in `_defaultManifest` directly to `assets/images/vehicles/dump_truck/details/*.png` with updated `width`, `height`, `sha256`, and `asset_identity_status: 'phase12_2_replacement_approved'` (preserving compatibility IDs and `55` active definitions with zero duplicate or inactive leftover registrations).
- `lib/game/components/vehicles/dump_truck/dump_truck_component.dart`:
  - Updated `_loadComponentSprites()` fallback paths to `vehicles/dump_truck/details/dump_truck_front_mudguard.png`, `vehicles/dump_truck/details/dump_truck_rear_tandem_mudguard.png`, `vehicles/dump_truck/details/dump_truck_fuel_tank.png`, and `vehicles/dump_truck/details/dump_truck_exhaust_stack.png`.
- `lib/game/components/vehicles/dump_truck/dump_truck_parts.dart`:
  - Updated `DumpTruckGeometrySpec` mounting coordinates & scales and restored full uncropped rendering on `DumpTruckFrontMudguardComponent` (`531x467`).
- Tests updated/added:
  - `test/phase12_1_dump_truck_alignment_test.dart` (updated arch landmarks to `266.0`, `242.0`, `652.0`).
  - `test/phase12_2_replacement_integration_test.dart` (validates exact replacement paths, dimensions, metadata, inactive legacy mudguards, driving/tipping stability, and renders all 7 required screenshots).

---

## 3. Calibrated Mounting Coordinates, Pivots & Visual Results
All coordinates are specified in `2720x1530` master space (`worldScale = 0.172`, `masterOriginX = 1340.0`, `masterGroundY = 1283.0`):

1. **Front Mudguard (`details/dump_truck_front_mudguard.png`, `531x467`, `priority = 3 < cabin 6`)**:
   - `frontMudguardMasterScale = 0.875`, `frontMudguardMasterX = 1836.250`, `frontMudguardMasterY = 855.940` (`Anchor.topLeft`), arch inner circle `(266, 300, r=206)` aligned directly over `frontAxleMasterX = 2069.0` (`wheelCenterMasterY = 1124.44`).
   - Renders seamlessly behind the cabin bolster without doubled arch lines or step occlusion while displaying the full dark-grey rear fender and mudflap.
2. **Rear Tandem Mudguard (`details/dump_truck_rear_tandem_mudguard.png`, `886x332`, `priority = 2 > chassis 1`)**:
   - `rearMudguardMasterScale = 400.0 / 410.0` (`0.97561`), `rearMudguardMasterX = 364.902`, `rearMudguardMasterY = 896.050` (`Anchor.topLeft`), shoulder centers `(242, 230)` and `(652, 230)` centered over `rearAftAxleMasterX = 601.0` and `rearForwardAxleMasterX = 1001.0`.
   - Spans cleanly over both tandem rear tyres with symmetric radial clearance, visible amber lights, rear mudflap, and exposed central leaf springs.
3. **Exhaust Stack (`details/dump_truck_exhaust_stack.png`, `187x614`, `priority = 5 < cabin 6`)**:
   - `exhaustMasterScale = 0.82`, `exhaustMasterX = 1860.112`, `exhaustMasterY = 375.56` (`Anchor.topLeft`), seated vertically behind the cabin rear wall with top curved outlet clearing the dump bed canopy and lower horizontal elbow entering cleanly behind the cab/chassis mount.
4. **Fuel Tank (`details/dump_truck_fuel_tank.png`, `543x309`, `priority = 5 > chassis 1`)**:
   - `fuelTankMasterScale = 0.52`, `fuelTankMasterX = 1271.0`, `fuelTankMasterY = 968.44` (`Anchor.topLeft`), upper dual strap brackets bolted flush onto the lateral chassis rail between the rear tandem mudguard and front frame hanger, with the 81 px genuine breather-hose cutout preserved transparently.

---

## 4. Verification Summary
- **Headless Game Screenshots** (`verification/phase12_2/screenshots/`):
  - `01_dump_truck_full.png`, `02_front_mudguard_alignment.png`, `03_rear_tandem_mudguard_alignment.png`, `04_exhaust_stack_mounting.png`, `05_fuel_tank_mounting.png`, `06_dump_truck_driving.png`, `07_dump_truck_bed_raised.png` — visually inspected and verified against `replacement_assembly_preview.png`.
- **`flutter analyze`** (`verification/phase12_2/test_reports/final_analyze.txt`): **0 issues in `lib/`**; 2 pre-existing `unused_local_variable` (`gesture`) warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`.
- **`flutter test -r expanded`** (`verification/phase12_2/test_reports/final_test.txt`): **271/271 passed in 1m 4s** (0 failures, 0 skipped).
- **`flutter build apk --debug`**: Built cleanly (`55.1s` Gradle task), final APK size **489,658,623 bytes** (`build/app/outputs/flutter-apk/app-debug.apk`).
- **Physical Android (`RMX5110`, Android 16, `OVYHIZRSDEHUFQRG`)**:
  - Installed (`Success`), cold-launched (`7052 ms`), verified via `08_rmx5110_live_rest.png` and ADB `FWD` driving + `BED UP` (`43°`) in `09_rmx5110_live_bed_raised.png`, with 0 Flutter/runtime crashes in `verification/phase12_2/logs/rmx5110_logcat.txt`.
- **Remaining Visual Defects**: None observed across rest, driving, and 43° raised-bed states.
