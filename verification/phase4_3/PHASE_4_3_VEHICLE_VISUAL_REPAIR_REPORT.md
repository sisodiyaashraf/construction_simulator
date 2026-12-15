# PHASE 4.3 — VEHICLE ASSET IDENTITY, COMPONENT MAPPING & VISUAL REPAIR REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`
**Separate Python Asset Processor:** `C:\Users\sk\Desktop\construction_asset_processor` — **UNTOUCHED**
**Physical Device Verified:** `RMX5110` (`OVYHIZRSDEHUFQRG`), Android 16, `2392x1080` landscape (`1080x2392` panel)

---

## 1. Executive Summary & Root Causes

Phase 4.3 replaced broken multi-view sheets and unrelated mechanical cutouts in the vehicle manifest and Flame renderers with visually verified isolated PNG cutouts (audited across 24 contact sheets in `verification/phase4_3/contact_sheets/`), repaired ground-contact geometry and articulation pivots, cleaned clipping of stray sheet fragments, and synchronized active vehicles with campaign missions and debug toggles.

### Primary Defects & Root Causes Fixed
1. **Whole-vehicle & multi-view sheets mapped as components:** Dump Truck (`502x263` / `530x268` / `528x226` / `500x223` whole-truck frames), Backhoe buckets (multi-diagram `07b_backhoe_articulated` strips), Heavy Haul deck/ramps/wheels (mis-proportioned or angled cutouts), and Mobile Crane hook (`cutout_02` tiny fragment) produced distorted, floating, or stacked visuals.
2. **Unresolved Telehandler chassis/cab cutouts:** Existing Telehandler chassis (`axle/differential`) and cab (`engine/exhaust`) assets were unrelated mechanical fragments; per strict asset identity rules, `idTelehandlerChassis` and `idTelehandlerCab` are explicitly tagged `asset_identity_status: 'unresolved_isolated_sprite'` in `GameAssetRepository` and rendered with a clean proportional yellow+slate procedural chassis and glass cab paired with verified isolated circular wheels, boom, forks, and outrigger sprites.
3. **Backhoe Loader rear boom orientation & kingpost gap:** `backhoe_loader_rear_excavator_assembly_parts_cutout_02.png` (`512x353`) stores its wide kingpost base at bottom-left and narrow dipper tip at top-right. Rendering unflipped on a left-extending rear arm caused the base to float outward and detach from the dipper top pin. Mirroring horizontally (`canvas.scale(-1.0, 1.0)`) around the rear kingpost pivot (`-108*scale, -46*scale`), aligning the dipper pivot at `(-109*scale, -68*scale)`, and matching `+rearBoomAngleRad` rotation fixed both connectivity and articulation.
4. **Excavator rebind ghosting in `DEV DEBUG`:** Calling `ConstructionWorld.applyConfig()` (for `DEV DEBUG` toggle) rebuilt `ExcavatorComponent` without updating `VehicleManager`, leaving the new Excavator `isVisible = true` overlapping non-Excavator vehicles. Added `VehicleManager.rebindExcavator(...)` inside `applyConfig()`.
5. **Top-bar overlap & mission/vehicle desync:** Leaving `DEV DEBUG` mode back to `OPERATOR` now automatically restores the active mission's assigned vehicle via `syncVehicleForActiveMission()`, and a duplicate `RESET`/`CAM FOLLOW` block in `_buildTopModeBar` was removed.

---

## 2. Asset Identity Audit & Mapping Changes (`GameAssetRepository` & `pubspec.yaml`)

24 annotated contact sheets (`verification/phase4_3/contact_sheets/01..24`) verified pixel bounds, transparency, and orientation prior to mapping:

| Vehicle | Component ID | Previous Mis-Mapped / Broken Source | Verified Phase 4.3 Asset / Handling |
|---|---|---|---|
| **Dump Truck** | `dumptruck_chassis` | Whole-truck frame (`502x263`) | `dumptruck_chassis_frame_rails_2_cutout_04.png` (`512x50`) + procedural cab-floor/axle bolster |
| **Dump Truck** | `dumptruck_cab` | Whole-truck frame (`530x268`) | `dumptruck_cab_shell_1_cutout_01.png` (`510x512`) |
| **Dump Truck** | `dumptruck_bed` | Whole-truck frame (`528x226`) | `dumptruck_dump_bed_1_cutout_01.png` (`512x247`) |
| **Dump Truck** | `dumptruck_front_wheel` / `rear_wheel` | Whole-truck frames (`500x223`, `501x226`) | `dumptruck_wheel_assembly_2_cutout_01.png` & `2_cutout_06.png` (`231x231` orthographic circular wheels) |
| **Dump Truck** | `dumptruck_hyd_cylinder` / `hyd_rod` | Stretched square cutouts | Portrait `160x540` barrel & `89x401` rod cutouts |
| **Telehandler** | `telehandler_chassis` / `telehandler_cab` | Differential axle & exhaust cutouts | Explicitly marked `unresolved_isolated_sprite`; clean proportional procedural cab & chassis until true isolated sprites exist |
| **Telehandler** | `telehandler_boom_base` / `inner` / `fork` | Multi-piece strip | `221x87` boom base (`cutout_01`), `127x53` inner boom (`cutout_03`), `156x112` level fork (`cutout_12`), `219x220` circular wheels (`cutout_02`), `164x275` outrigger (`cutout_04`) |
| **Backhoe Loader** | `backhoe_chassis` / `cab` | Grey shaft housing & mis-scaled cab | `engine_system_1_cutout_05.png` (`512x384` yellow hood) + `operator_cabin_..._cutout_01.png` (`510x512`) + steel frame rail |
| **Backhoe Loader** | Front arm & bucket | Unclipped fragments | `cutout_14.png` (`512x326`) & `cutout_01.png` (`512x365`) |
| **Backhoe Loader** | Rear boom, dipper & bucket | Unflipped boom + sub-diagram strips on bucket | `parts_cutout_02.png` (`512x353`, mirrored + bottom-right tip clipped), `parts_cutout_01.png` (`298x512`, stray ear/teeth clipped), `parts_cutout_03.png` cropped via `srcPos: (68,0), srcSize: (372,411)`, wheels `285x285` & `378x377`, `parts_cutout_02.png` (`283x512` stabilizer) |
| **Heavy Haul** | Trailer deck / gooseneck / ramp / wheel | Non-orthographic / mis-aligned deck cutouts | `cutout_10.png` (`512x61` flat deck), `cutout_13.png` (`413x238` gooseneck), `cutout_12.png` (`257x66` ramp), `cutout_09.png` (`263x262` circular trailer wheel) |
| **Mobile Crane** | `crane_hook_block` / `crane_superstructure` | Tiny fragment (`cutout_02`) & floating top-right hook icon in turret sprite | `cutout_15.png` (`283x477` yellow pulley hook block rendered at `34*scale x 57*scale`) & superstructure top-right corner clip (`x>330, y<65`) |
| **Excavator** | All 8 components | Verified Stage 13.3 baseline | **Unchanged** (preserved) |

---

## 3. Code & Asset Changes Made

- [pubspec.yaml](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/pubspec.yaml) — Declared all 24 newly mapped isolated vehicle component cutout PNG paths.
- [game_asset_repository.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/data/repositories/game_asset_repository.dart) — Updated `_defaultManifest` entries, added unresolved-sprite metadata for `idTelehandlerChassis`/`idTelehandlerCab`, and added `isResolvedIsolatedAsset()` & `unresolvedVehicleAssetIds`.
- [dump_truck_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/dump_truck/dump_truck_component.dart) — Rebuilt right-facing chassis bolster, grounded orthographic front/tandem wheels, clipped cab arch over front wheel, bed tipping kinematics, and dynamic chassis-to-bed hoist cylinder/rod extension.
- [telehandler_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/telehandler/telehandler_component.dart) — Paired verified circular wheels, outer/inner telescopic boom, fork carriage, and outrigger with proportional procedural chassis and cab.
- [backhoe_loader_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/backhoe_loader/backhoe_loader_component.dart) — Added steel tractor frame rail, grounded large/small treaded wheels, clipped rear dipper/bucket, and mirrored rear excavator boom pinned cleanly to kingpost (`-108*scale, -46*scale`) and dipper (`-109*scale, -68*scale`).
- [heavy_haul_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart) — Aligned trailer wheel ground contact (`trWheelCenterY`), gooseneck fifth-wheel seating, flat lowboy deck, and hinged loading ramp (`0° -> ~150°` ground contact). Also cleaned a curly-brace lint in `unloadEquipmentCargo()`.
- [mobile_crane_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/mobile_crane/mobile_crane_component.dart) — Clipped stray top-right superstructure icon, aligned outriggers on road surface, and mounted vertical pulley hook block (`cutout_15`) with portrait proportions on the winch cable.
- [vehicle_manager.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/vehicle_manager.dart), [construction_world.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/world/construction_world.dart), [construction_game.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/construction_game.dart), [operator_controls_overlay.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/ui/operator_controls_overlay.dart) — Added `rebindExcavator`, `syncVehicleForActiveMission()`, `handleTopBarVehicleAction()`, cropped Backhoe rear bucket, omitted unresolved Telehandler sprites, and removed duplicate top-bar controls.
- [phase4_3_vehicle_asset_mapping_test.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/test/phase4_3_vehicle_asset_mapping_test.dart) — Added 6 automated unit/asset tests verifying manifest identity mappings, `unresolvedVehicleAssetIds`, and zero invalid whole-sheet regressions.

---

## 4. Physical Device Verification (`RMX5110` / `OVYHIZRSDEHUFQRG`)

Verification screenshots (`verification/phase4_3/screenshots/01..12`) and runtime logs (`verification/phase4_3/logs/device_runtime_logcat.txt`):
- **Dump Truck (`01_dump_truck_rest.png`, `02_dump_truck_tipped.png`):** Cohesive right-facing truck grounded cleanly on circular front & tandem rear wheels; cab well centered over front axle; bed tips to `37°` with hoist barrel & piston rod connected between chassis and bed pivots.
- **Excavator Preservation (`03_excavator_on_level4.png`):** Existing 8-component articulated Excavator continues to render cleanly without distortion.
- **Telehandler (`04_telehandler_rest.png`, `05_telehandler_articulated.png`):** Verified circular wheels grounded, stabilizer (`STAB ON`) grounded, boom pitches (`25.7°`), inner boom extends (`54%`), and fork tilts (`17.1°`) cleanly; `DEV DEBUG` toggle does not spawn Excavator ghost overlap.
- **Backhoe Loader (`06_backhoe_rest.png`, `07_backhoe_articulated.png`):** Stabilizer leg deploys cleanly; front loader arm/bucket lifts (`28.0°`); rear boom connects seamlessly at kingpost and dipper top pin with zero floating fragments, lifting cleanly to `34.4°` (`Dipper: 60.0°`) and holding `3011 vol` excavated soil.
- **Heavy Haul + Lowboy (`08_heavy_haul_rest.png`, `09_heavy_haul_ramp.png`):** Tractor cab/sleeper couples via curved gooseneck to flat lowboy deck with circular trailer wheels grounded; `RAMP DN` lowers trailer ramp to `100%` road contact and activates `LOAD EQ`.
- **Mobile Crane (`10_mobile_crane_rest.png`, `11_mobile_crane_articulated.png`):** Multi-axle carrier grounded, outriggers deploy cleanly (`DEPLOYED (DRIVE LOCKED)`), turret superstructure free of stray icon artifact, boom pitches (`37.1° -> 58.1°`), and portrait yellow pulley hook block hangs vertically on winch cable.
- **Mission-to-Vehicle Sync (`12_mission_vehicle_sync_level4.png`):** Switching `DEV DEBUG` back to `OPERATOR` while previewing Mobile Crane automatically snaps Level 4 back to `TRUCK` (Dump Truck), preserving `3 / 8 COMPLETED | 2450 COINS`.
- **Runtime Logcat & Frame Rate:** `BufferQueueProducer` logged `54.36` to `60.16 fps`; zero Flutter exceptions or `AndroidRuntime` crashes recorded in `verification/phase4_3/logs/device_runtime_logcat.txt`.

---

## 5. Analysis, Test Suite & Build Verification

- **`flutter analyze`** (run after final edit, saved in `verification/phase4_3/test_reports/final_analyze.txt`): **0 issues in `lib/`** (exit code 1 due only to 2 pre-existing `unused_local_variable` warnings for `gesture` in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **`flutter test -r expanded`** (run after final edit, saved in `verification/phase4_3/test_reports/final_test.txt`): **`259 / 259` tests passed** (0 failures, 0 skipped), retaining all 253 existing tests plus all 6 new `test/phase4_3_vehicle_asset_mapping_test.dart` tests.
- **`flutter build apk --debug`**: Built cleanly (`build/app/outputs/flutter-apk/app-debug.apk`, **`489,656,597` bytes**) immediately prior to the cosmetic curly-brace lint fix in `heavy_haul_component.dart:112` and installed/verified on `RMX5110`.

---

## 6. Per-Vehicle Status & Open Items

| Vehicle | Visual Repair Status | Notes / Open Items |
|---|---|---|
| Excavator | **PASS (Preserved)** | Unmodified Stage 13.3 baseline intact |
| Dump Truck | **PASS** | Isolated cab, bed, rail, wheels & portrait hoist verified on `RMX5110` |
| Backhoe Loader | **PASS** | Mirrored rear boom & cropped bucket/dipper verified on `RMX5110` |
| Heavy Haul + Lowboy | **PASS** | Grounded wheels, deck, gooseneck & `100%` deployed ramp verified on `RMX5110` |
| Mobile Crane | **PASS** | Clipped turret, outriggers, boom & portrait pulley hook verified on `RMX5110` |
| Telehandler | **PASS WITH DOCUMENTED UNRESOLVED SPRITES** | Clean visuals on `RMX5110`; `idTelehandlerChassis` and `idTelehandlerCab` explicitly flagged `unresolved_isolated_sprite` (using procedural chassis/cab overlays alongside verified circular wheels, boom & forks) because no valid isolated chassis/cab cutouts exist in the source sheet pack |
