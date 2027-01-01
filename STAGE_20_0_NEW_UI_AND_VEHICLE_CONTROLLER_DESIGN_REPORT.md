# STAGE 20.0 — COMPLETE UI REDESIGN & MODERN VEHICLE CONTROLLER DESIGN REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Target Physical Device:** Realme `RMX5110` (Android 16 / API 36, `2392×1080` landscape @ `480 dpi` = `797.33 × 360.0` logical dp)  
**Date:** 2026-12-31  
**Stage Type:** Design Proposal & Isolated Visual Prototypes (NO production code or save-data changes)

---

## 1. New Visual Identity (Replacing Stage 19 Card-Heavy UI)

- **Palette:** Deep matte charcoal/graphite (`#0B0E12` base, `#141A22` panels, `#121820` translucent glass at ~60% alpha), `1 px` hairline structural borders (`#283240`), and restrained construction-orange (`#F57C00`) reserved strictly for primary actions and active control states.
- **Typography & Hierarchy:** Crisp uppercase headers with wide tracking, tabular monospace telemetry (`CR`, `MISSIONS`, `LVL`), and tight `4–6 px` industrial corner radii instead of oversized rounded cards.
- **Before / After Shift:** Replaces stacked rounded cards, yellow gradients, and decorative containers with full-bleed backgrounds/vehicle stages, pinned action bars, and HUD-first translucent overlays.

---

## 2. All Ten Screen Proposals

1. **Main Menu:** Full-bleed dark-industrial hangar stage with large vehicle showcase, slim top telemetry bar (`MISSIONS 0/30`, `WALLET`, Settings icon), and a compact bottom-left 3-item action rail (`CAMPAIGN` primary orange, `FLEET GARAGE`, `SETTINGS`).
2. **Vehicle Garage:** Split workspace — slim left fleet rail (5 active vehicles; Backhoe Loader & Cement Mixer remain paused/excluded), large center vehicle stage, and a **pinned bottom action bar** with spec chips + `DEPLOY MISSION` always visible at `360 dp` height (fixes Stage 19.7 below-the-fold `PLAY`).
3. **Campaign / Mission Selection:** Full-width compact grid with slim top filter strip (`ALL (30)`, `CH 1–4`), flat hairline mission rows/tiles showing vehicle, site, and reward, keeping all 30 missions immediately playable.
4. **Mission Briefing:** Translucent slide-over industrial sheet showing mission title, assigned/companion vehicles, ordered objectives, reward, and pinned `LAUNCH` / `BACK` bar.
5. **Loading Screen:** Full-screen dark slate with centered mini-excavator loader, real readiness status label, and inline `RETRY` / `BACK` recovery on failure.
6. **Gameplay HUD:** Single non-overlapping top bar: `MENU` pinned top-left, compact single-line expandable objective pill top-center, and `CAM` / `EQUIP` / `INTERACT` / `MODE` toggles top-right (fixes Stage 19.7 `MENU` overlap).
7. **Vehicle Controller (New Virtual Joystick System):** Translucent circular virtual joysticks with deadzone, adjustable sensitivity (`0.5×–1.5×`), adjustable opacity (`30%–100%`), optional compact rocker alternative layout, and zero center-screen obstruction.
8. **Pause Menu:** Compact `340 dp` translucent-glass modal with primary `RESUME` and a `2×2` grid (`RESTART`, `SETTINGS`, `CAMPAIGN`, `HOME`) that fits cleanly inside `360 dp` height with zero edge clipping (fixes Stage 19.7 Pause clipping).
9. **Settings:** Clean split-column preferences sheet exposing only real supported settings (`Sound Effects`, `Camera Follow`, `FPS Counter`, `World Coordinates`, `Controller Opacity`, `Joystick Sensitivity`, `Control Layout`, conditional `Ad Privacy Choices`, and Reset confirmations).
10. **Mission Completion & Rewards:** Compact industrial debrief panel with real objective/excavation stats, animated coin count-up, `AnimatedWalletBadge`, optional `+150` rewarded-ad card, and `MISSIONS` / `REPLAY` / `HOME` / `CONTINUE` bar.

---

## 3. Five Active Vehicle Controller Designs & Existing Action Mapping

Every control maps 1:1 to an existing verified gameplay input without altering vehicle physics:

1. **Hydraulic Excavator (`ExcavatorOperatorInput` / `OperatorControlAction`):**
   - **Left Horizontal Joystick (`DRIVE`):** `-X` → `moveReverse`, `+X` → `moveForward`.
   - **Right 2-Axis Joystick (`BOOM / STICK`):** `+Y/-Y` → `boomRaise` / `boomLower`, `+X/-X` → `stickExtend` / `stickRetract`.
   - **Compact Action Cluster:** `SLEW L/R` (`cabinLeft` / `cabinRight`), `BKT OPN/CRL` (`bucketOpen` / `bucketCurl`), `DIG` (`dig`), `DUMP` (`dump`).
2. **Articulated Dump Truck (`DumpTruckComponent`):**
   - **Left Horizontal Joystick (`DRIVE`):** `isDrivingReverse` / `isDrivingForward`, plus `BRAKE` (`isBraking`) & `PARK` (`toggleParkingBrake()`).
   - **Right Vertical Rocker/Joystick (`BED`):** `isRaisingBed` / `isLoweringBed`, plus `UNLOAD` (`isUnloadingCargo`).
3. **Telescopic Handler (`TelehandlerComponent`):**
   - **Left Horizontal Joystick (`DRIVE`) + Outriggers:** `isDrivingReverse` / `isDrivingForward`, `isBraking`, `OUT DN/UP` (`isDeployingOutriggers` / `isRetractingOutriggers`).
   - **Right 2-Axis Joystick (`BOOM`):** `isRaisingBoom` / `isLoweringBoom` (Y), `isExtendingBoom` / `isRetractingBoom` (X).
   - **Fork & Cargo Cluster:** `FK UP/DN` (`isTiltingForkUp` / `isTiltingForkDown`), `PICKUP/PLACE` (`performTelehandlerInteract()`).
4. **Heavy Haul & Lowboy (`HeavyHaulComponent`):**
   - **Left 2-Axis Joystick (`TRACTOR`):** `moveForward` / `moveReverse` (Y or X), `steerLeft` / `steerRight`.
   - **Right Trailer Cluster:** `RAMP DN/UP` (`deployRamps` / `retractRamps`), `CARGO` (`cycleCargoType()`), `LOAD EQ` (`performHeavyHaulLoadEquipment()`), `SECURE` (`toggleCargoSecuring()`), `UNLOAD` (`performHeavyHaulUnloadEquipment()`).
5. **Mobile Crane (`MobileCraneComponent`):**
   - **Left Horizontal Joystick (`CARRIER`) + Stabilizers:** `moveReverse` / `moveForward`, `brake`, `STAB ON/OFF` (`deployOutriggers` / `retractOutriggers`).
   - **Right 2-Axis Joystick (`BOOM`):** `raiseBoom` / `lowerBoom` (Y), `extendBoom` / `retractBoom` (X).
   - **Slew & Winch Cluster:** `ROT L/R` (`rotateLeft` / `rotateRight`), `HOOK UP/DN` (`raiseHook` / `lowerHook`), `ATTACH/RELEASE` (`performMobileCraneHookAction()`).

---

## 4. Responsive Strategy & Stage 19.7 Defect Resolutions

- **Target Matrix:** `2392×1080` (`RMX5110` `797×360` dp), `1280×720`, `800×400`, `797×360`, `1920×1080`, `2560×1600`.
- **Stage 19.7 Defect 1 (`MENU` overlap):** Resolved by placing `MENU`, the single-line objective pill, and right-side toggles in one `Row` with `Expanded` center pill.
- **Stage 19.7 Defect 2 (`PauseOverlay` clipping at `360 dp`):** Resolved by `2×2` secondary button grid inside a `340 dp` compact modal.
- **Stage 19.7 Defect 3 (`Garage` `PLAY` below fold):** Resolved by pinning the spec + `DEPLOY MISSION` bar at the bottom of the right showcase column.

---

## 5. Isolated Prototype Screenshots (`verification/stage20_0/`)

Rendered via `test/stage20_0_design_prototypes_test.dart` (1/1 passed, zero layout overflows):
- `proto_01_main_menu_rmx5110.png`
- `proto_02_garage_rmx5110.png`
- `proto_03_gameplay_excavator_rmx5110.png`
- `proto_04_controller_crane_rmx5110.png`
- `proto_05_pause_rmx5110.png`
- `proto_06_gameplay_excavator_1280x720.png`

---

## 6. Files Created/Modified & Preservation Confirmation

- **Created:** `test/stage20_0_design_prototypes_test.dart`, `verification/stage20_0/*.png`, `STAGE_20_0_NEW_UI_AND_VEHICLE_CONTROLLER_DESIGN_REPORT.md`.
- **Modified Production Files:** **None** (`git diff --stat` empty). Production gameplay, physics, save data, monetization, `pubspec.yaml`, and Construction Simulator 2 are completely untouched.
