# Phase 12.1 — Dump Truck Visual Assembly Repair Report

## 1. Root Causes Identified
1. **Front Tyre Misalignment**:
   - `DumpTruckGeometrySpec` used `chassisMasterScale = 0.89` and `chassisMasterX = 306.0`, placing the chassis front axle hub (`x = 1803` in `dump_truck_chassis.png`) at `306.0 + 1803 * 0.89 = 1910.67` master px instead of `frontAxleMasterX = 2071.0` (**~160.3 master px / ~27.6 world px behind the front tyre**). That left the black chassis axle hub & leaf spring visibly exposed behind the front tyre.
2. **Cabin & Chassis Disconnection**:
   - Shrinking the chassis to `0.89` misaligned its cab-mounting pedestals behind the cabin while positioning `cabinMasterY = 316.0` placed the cabin arch center `(294, 1690)` at `y = 1059.6` (**~45 master px above the front wheel center**), producing a vertical gap beneath the cabin skirt and steps.
3. **Hidden / Misaligned Mudguards**:
   - `showExteriorFrontMudguard` defaulted to `false`, removing the rear-left yellow+grey fender, side marker, and mudflap around the front wheel. `front_mudguard` also had `frontMudguardMasterScale = 0.22` (too small for the wheel arch) and includes a redundant right-hand bumper corner stub.
   - `rear_mudguard` had `rearMudguardMasterScale = 0.40` (arch spacing `900 * 0.40 = 360` master px vs `400` px tandem axle spacing; inner arch radius `143.2` vs `175.3` visible tyre radius), causing misalignment and tyre-to-arch crowding.

---

## 2. Structural Alignment & Layering Fixes Applied
Locked the entire truck to the rigid chassis (`dump_truck_chassis.png` at `chassisMasterScale = 1.00`, `chassisMasterX = 266.0`, `chassisMasterY = 794.44`) in `2720x1530` master space scaled uniformly by `worldScale = 0.172`:

- **Wheels (`wheelMasterScale = 0.160`)**:
  - `wheelDiameterMaster = 317.12` (`54.545` world px; `wheelRadiusPx = 27.27232`), grounded at `wheelCenterMasterY = 1124.44` (`local y + size.y/2 = 0.0`).
  - Master axle X centers locked to the three measured chassis hubs:
    - Rear aft hub (`335`): **`601.0`** (`-127.108` world px)
    - Rear forward hub (`735`): **`1001.0`** (`-58.308` world px; `68.80` px tandem spacing -> **`+14.26` px clear gap**)
    - Front hub (`1803`): **`2069.0`** (`+125.388` world px)
- **Driver Cabin (`cabinMasterScale = 0.452`)**:
  - Positioned at `cabinMasterX = 1936.112`, `cabinMasterY = 357.56` so its integrated wheel arch (`cx=294, cy=1690`) is concentric with `frontAxleMasterX` (`2069.0`) and seated directly over the chassis cab-mount towers and front leaf springs.
- **Front Mudguard (`frontMudguardMasterScale = 0.346`, `priority = 3 < cabin 6`)**:
  - Enabled by default (`showExteriorFrontMudguard = true`), positioned at `(1822.724, 841.10)` concentrically around `frontAxleMasterX`, and source-cropped at `x = 0..1160` (`frontMudguardSrcCropWidth`) to preserve the full rear-left yellow+grey arch, side marker, and mudflap behind the cabin without protruding under the boarding steps or duplicating the front bumper.
- **Rear Mudguard (`rearMudguardMasterScale = 0.454`, `priority = 2`)**:
  - Positioned at `(357.896, 859.20)` centered on `(rearAft + rearFwd) / 2 = 801.0` (`arch spacing = 408.6` master px matching `400.0` tandem axle spacing; inner arch radius `162.5` > visible tyre radius `155.8`), bolted onto the rear chassis frame.
- **Details, Bed Hinge & Hoist**:
  - `fuelTankMasterScale = 0.165` (`1246.0, 976.44`) seated flush beneath chassis rail; `exhaustMasterScale = 0.36` (`1844.112, 375.56`) bolted onto chassis behind cabin.
  - `dumpBed` (`bedMasterScale = 0.715`) rear hinge pinhole `(335/2450, 843/899)` locked directly onto chassis rear pivot eye `(400.0, 882.44)`.
  - `hoistLowerPin` locked to chassis trunnion pinhole `(1717.0, 832.44)`.

---

## 3. Files Modified & Created
- Backups saved to `verification/phase12_1/backups/20261215_203200/*.dart.bak`.
- Modified:
  - `lib/game/components/vehicles/dump_truck/dump_truck_parts.dart`
  - `lib/game/components/vehicles/dump_truck/dump_truck_component.dart`
  - `lib/game/components/vehicles/vehicle_scale_config.dart`
  - `test/phase12_dump_truck_integration_test.dart`
- Created:
  - `test/phase12_1_dump_truck_alignment_test.dart`
  - `verification/phase12_1/screenshots/01_rest_alignment.png` .. `07_full_vehicle.png` (real Flutter `GameWidget` renders)
  - `verification/phase12_1/screenshots/08_rmx5110_live.png` (physical `RMX5110` Android 16 verification)

---

## 4. Verification Results
- **`flutter pub get`**: Clean dependency resolution.
- **`flutter analyze`** (`verification/phase12_1/test_reports/final_analyze.txt`): **0 issues in `lib/`**; 2 pre-existing `unused_local_variable` (`gesture`) warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`.
- **`flutter test -r expanded`** (`verification/phase12_1/test_reports/final_test.txt`): **269/269 passed in 39s** (0 failures, 0 skipped).
- **`flutter build apk --debug`**: Built cleanly (`68.6s` Gradle task), final APK size **489,658,339 bytes** (`build/app/outputs/flutter-apk/app-debug.apk`).
- **Physical Device (`RMX5110`, Android 16, `OVYHIZRSDEHUFQRG`)**: Installed (`Success`), cold-launched (`3324 ms`), and visually verified via `08_rmx5110_live.png` confirming unified assembly in live Level 4 gameplay.
- **Preservation Confirmed**: Excavator, Telehandler, Backhoe Loader, Heavy Haul, Mobile Crane, mission rewards/progression, and `C:\Users\sk\Desktop\construction_asset_processor` were not modified.
