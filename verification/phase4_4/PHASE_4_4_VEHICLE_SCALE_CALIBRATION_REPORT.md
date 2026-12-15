# PHASE 4.4 — VEHICLE SCALE, PROPORTION, WHEEL SPACING & GROUND-CONTACT CALIBRATION REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`
**Separate Python Asset Processor:** `C:\Users\sk\Desktop\construction_asset_processor` — **UNTOUCHED**
**Physical Device Verified:** `RMX5110` (`OVYHIZRSDEHUFQRG`), Android 16, `2392x1080` landscape (`1080x2392` display panel)
**Logical World Reference:** `1280x720` (`ResponsiveFixedResolutionViewport`), `groundSurfaceY = 120.0`, reference Excavator (`ExcavatorComponent`: `400 x 218` component bounds, `258.6 px` undercarriage tracks at `scale = 0.185`, `~170 px` cabin height)

---

## 1. Centralized Scale Configuration (`VehicleScaleConfig`)

Created [vehicle_scale_config.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/vehicle_scale_config.dart) to centralize per-vehicle world scale, component bounding sizes, front/rear/trailer wheel radii, sorted horizontal axle X offsets, ground contact offset (`0.0` at `Anchor.bottomCenter`), and primary articulation pivot offsets — replacing fragmented hardcoded scales across all 5 non-excavator vehicles without touching camera zoom or Excavator scaling.

---

## 2. Original vs Corrected Dimensions, Scales, Axles & Wheel Spacing

| Vehicle | Original Scale & Key Dimensions (Phase 4.3) | Calibrated Phase 4.4 Scale & Dimensions | Wheel Diameters & Axle Coordinates (World px from bottom-center) | Rear Tyre Spacing (Before → After) |
|---|---|---|---|---|
| **Excavator (Reference)** | `0.185` (`400x218`, `258.6 px` tracks, `~170 px` cab) | **Unchanged (`0.185`)** | Undercarriage span `[-129.3, +129.3]` | Preserved benchmark |
| **Dump Truck** | `0.45` (`360x160`, `234 px` chassis, `57.6 px` wheels, `~115 px` tall) | **`0.72`** (`420x220`, **`377.3 px` chassis**, `133.9 px` cab, `~150 px` tall) | Front & Rear: **`63.36 px` dia** (`31.68 px` radius); Axles: **`[-139.68, -61.92, +120.96]`** | `36.0 px` c-c (`-74.25` vs `-38.25`, **`-21.6 px` overlap!**) → **`77.76 px` c-c (`+14.40 px` clear air gap)** |
| **Telehandler** | `0.55` (`340x150`, `147.4 px` frame, `64.9 px` wheels) | **`0.80`** (`440x210`, **`252.8 px` frame**, `~144 px` tall) | Front & Rear: **`72.0 px` dia** (`36.0 px` radius); Axles: **`[-86.4, +86.4]`** (`172.8 px` wheelbase) | `99.0 px` c-c (`+34.1 px` gap) → **`172.8 px` c-c (`+100.8 px` gap)** |
| **Backhoe Loader** | `0.55` (`360x160`, `132 px` frame, `47.3 / 34.1 px` wheels) | **`0.86`** (`480x220`, **`206.4 px` frame**, `~130 px` cab top) | Rear: **`75.68 px` dia** (`37.84 px` r); Front: **`55.04 px` dia** (`27.52 px` r); Axles: **`[-53.32, +82.56]`** | `85.25 px` c-c → **`135.88 px` c-c (`+70.52 px` clear gap)** |
| **Heavy Haul + Lowboy** | `0.55` (`620x160`, `110 px` tractor, `24.75 px` truck / `19.8 px` trailer wheels) | **`0.95`** (`760x220`, **`266 px` tractor + `270.8 px` deck**, **`~569 px` coupled rig**) | Tractor: **`53.2 px` dia** (`26.6 px` r), Axles `[-112.1, -47.5, +91.2]`; Trailer: **`43.7 px` dia** (`21.85 px` r), Hitch axles `[-305.9, -254.6, -203.3]` | Tractor tandem `24.75 px` c-c (`0 px` gap) / Trailer `22.0 px` c-c (`+2.2 px` gap) → **Tractor `64.6 px` (`+11.4 px` gap) & Trailer `51.3 px` (`+7.6 px` gap)** |
| **Mobile Crane** | `0.55` (`380x160`, `165 px` carrier, `24.75 px` wheels) | **`0.92`** (`520x240`, **`309.1 px` carrier**, `~160 px` turret height) | All 4 Carrier Axles: **`51.52 px` dia** (`25.76 px` r); Axles: **`[-121.44, -62.56, +53.36, +112.24]`** | `24.75 px` c-c (`0 px` gap) → **`58.88 px` c-c per tandem (`+7.36 px` clear gap)** |

---

## 3. Ground-Contact & Articulation Pivot Corrections

- **Wheel Grounding & Rolling Speed:** Every wheel center sits strictly at `wheelCenterY = -wheelRadius` (`Anchor.bottomCenter`), keeping all tyres touching `y = groundSurfaceY = 120.0` with zero sinking or floating. Updated `wheelRadiusPx`, `truckWheelRadiusPx`, and `trailerWheelRadiusPx` on each vehicle component to match `VehicleScaleConfig` so wheel spin angular velocity (`v / r`) matches ground travel.
- **Dump Truck Rear Tandem & Hoist:** Added dark walking-beam rear tandem suspension bracket spanning `-139.68 .. -61.92`, recalculated rear bed hinge (`-147.6, chY + 5.76`), hoist chassis pin (`-14.4, chY + 18.72`), moving bed pin, tailgate flap, and `computeRearDischargeWorld()` (`position.x - 165.0, position.y - 45.0`).
- **Telehandler & Mobile Crane Telescopic Boom Continuity:** Eliminated inner-boom air gaps at high extension ratios so inner booms remain nested inside outer sleeves up to `100%` extension (`computeForkTipWorld` & `computeHookTipWorld` synced to scaled root/boom pivots). Adjusted raised/deployed outrigger strokes (`23.0 * s` / `14.0 * s`) so pads retract above ground during driving and touch `y = 0.0` cleanly when deployed.
- **Backhoe Loader Front & Rear Reach:** Scaled `computeRearBucketTipWorld()` and `computeFrontBucketTipWorld()` to `s = 0.86`, preserving exact tower-arm resting droop (`+42*s` -> `0.353 rad`) so both rear trench excavation and front loader soil scooping remain accurate on the terrain surface.
- **Heavy Haul Coupling & Ramp Ground Contact:** Coupled gooseneck cleanly over the fifth-wheel pivot (`-79.8 px`) between the separated tractor tandem tyres, anchored loading ramp hinge onto `-342*scale` with `-0.44 rad * deployRatio` rotation so the deployed ramp touches road level without a tail gap, and updated `computeLowboyDeckWorld()`.

---

## 4. Modified & Created Files

- **Created:** [vehicle_scale_config.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/vehicle_scale_config.dart)
- **Modified:**
  - [dump_truck_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/dump_truck/dump_truck_component.dart)
  - [telehandler_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/telehandler/telehandler_component.dart)
  - [backhoe_loader_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/backhoe_loader/backhoe_loader_component.dart)
  - [heavy_haul_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart)
  - [mobile_crane_component.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/lib/game/components/vehicles/mobile_crane/mobile_crane_component.dart)
- **Tests Created:** [phase4_4_vehicle_scale_calibration_test.dart](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/test/phase4_4_vehicle_scale_calibration_test.dart)

---

## 5. Physical-Device Verification (`RMX5110` / `OVYHIZRSDEHUFQRG`)

Captured on connected `RMX5110` at normal gameplay zoom (`1280x720` viewport logic across `2392x1080` screen) in [verification/phase4_4/screenshots/](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/verification/phase4_4/screenshots/):
1. `01_excavator_reference.png` — Reference Excavator benchmark at Level 4 Obj 2 (`258.6 px` tracks).
2. `02_dump_truck_rest.png` — Calibrated Dump Truck (`0.72` scale), clear gap between rear tandem tyres (`-139.68` vs `-61.92`), all 3 tyres grounded cleanly.
3. `03_dump_truck_moving_wheels.png` — Rolling forward at `Vel: 87.0 px/s`; wheels rotate smoothly around their individual axle centers without vertical drift or overlap.
4. `04_dump_truck_bed_raised.png` — Bed elevated to `43.0°` with cab clearance intact, tailgate swung open, and hoist cylinder/piston rod spanning chassis-to-bed pins cleanly.
5. `05_telehandler_rest.png` — Calibrated Telehandler (`0.80` scale, `72 px` tyres, `172.8 px` wheelbase).
6. `06_telehandler_extended.png` — Pitch `25.7°`, extension `90%`, tilt `17.7°`, outriggers deployed cleanly onto road (`DEPLOYED (LOCKED)`), zero boom disconnection.
7. `07_backhoe_rest.png` — Calibrated Backhoe Loader (`0.86` scale, `75.7 px` rear / `55.0 px` front tyres, cohesive frame, front & rear buckets grounded cleanly).
8. `08_backhoe_working.png` — Stabilizers deployed, Front Arm `20.4°`, Rear Boom `25.7°`, Dipper `60.0°`, real trench excavated and `2931 vol` collected into rear bucket.
9. `09_heavy_haul_rest.png` & `10_heavy_haul_ramp.png` — Calibrated Heavy Haul + Lowboy (`0.95` scale, `~569 px` coupled rig, separated tandem tractor tyres & tri-axle trailer tyres, ramp anchored cleanly onto trailer rear deck at `Ramps: 100%` touching road surface; note `09` and `10` both captured with `Ramps: 100%` active in session — pre-calibration rest baseline was captured in Phase 4.3 `08_heavy_haul_rest.png`).
10. `11_mobile_crane_rest.png` & `12_mobile_crane_extended.png` — Calibrated 4-axle Mobile Crane (`0.92` scale, `51.5 px` tyres with `+7.36 px` tandem separation, `Pitch: 57.7° -> 63.0°`, `Ext: 100%`, `Winch Cable: 153 px`, outriggers grounded `DEPLOYED (DRIVE LOCKED)`, inner boom nested seamlessly inside outer boom).
- **Runtime Logcat** ([device_runtime_logcat.txt](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/verification/phase4_4/logs/device_runtime_logcat.txt)): `BufferQueueProducer` recorded `57.29–60.35 fps`; zero crashes or runtime exceptions.

---

## 6. Test, Analysis & Build Results

- **`flutter analyze`** ([final_analyze.txt](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/verification/phase4_4/test_reports/final_analyze.txt), run after final edit): **0 issues in `lib/`** (2 pre-existing `unused_local_variable` warnings for `gesture` in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **`flutter test -r expanded`** ([final_test.txt](file:///C:/Users/sk/Desktop/ashrafprojects/construction_simulator/verification/phase4_4/test_reports/final_test.txt), run after final edit): **`264 / 264` tests passed** (0 failures, 0 skipped), including all 259 baseline tests (with full Levels 1–8 end-to-end audit in `phase4_end_to_end_audit_test.dart`) plus 5 new calibration tests in `phase4_4_vehicle_scale_calibration_test.dart`.
- **Debug APK (`build/app/outputs/flutter-apk/app-debug.apk`):** `489,656,597` bytes (built and installed on `RMX5110` prior to the single curly-brace lint fix in `heavy_haul_component.dart:121`).

---

## 7. Overall Vehicle Calibration Status

| Vehicle | Status | Remaining Visual Defects |
|---|---|---|
| Excavator (Reference) | **PASS** | None (preserved unchanged) |
| Dump Truck | **PASS** | None (`63.36 px` tyres with `+14.40 px` rear tandem air gap, `0.72` scale verified on `RMX5110`) |
| Telehandler | **PASS** | None on scale/grounding (`idTelehandlerChassis` & `idTelehandlerCab` remain procedural overlays as flagged in Phase 4.3 due to missing isolated artwork) |
| Backhoe Loader | **PASS** | None |
| Heavy Haul + Lowboy | **PASS** | None (rest vs `0%` ramp re-capture not separately repeated after ramp hinge tweak; `Ramps: 100%` verified grounded cleanly) |
| Mobile Crane | **PASS** | None (with high-pitch `63°` boom extension extending slightly behind upper `CAM FOLLOW` badge cleanly) |
