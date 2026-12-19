# PHASE 16.2 — MOBILE CRANE ASSEMBLY CONNECTIVITY & MISSING PARTS AUDIT REPORT

## FINAL AUDIT VERDICT: PASS WITH FINDINGS — TARGETED REGENERATION AND CONNECTION WORK REQUIRED

A comprehensive, read-only audit of Mobile Crane component inventory, assembly connectivity, cutout artwork, luffing hydraulic cylinders, winch drum, outrigger stabilization, and runtime Flame implementation in `mobile_crane_component.dart` was conducted.

Both the Flutter project (`construction_simulator`) and asset processor (`construction_asset_processor`) remained **100% read-only and unchanged** throughout this phase. Physical-device testing remains strictly blocked until assembly corrections are completed.

---

## 1. COMPONENT INVENTORY & ASSETS AUDIT

The `assets/images/vehicles/mobile_crane/components/` directory contains **510 PNG cutouts** across 24 master sheets. All cutouts are in RGBA 32-bit color mode with genuine alpha transparency.

However, the current runtime implementation in `GameAssetRepository` maps only 8 cutouts, leaving several functional sub-assemblies procedurally drawn or unmapped:

| Sub-Assembly | Currently Mapped Asset | Status | Defect / Finding |
| :--- | :--- | :---: | :--- |
| **Carrier Chassis** | `road_driving..._1_cutout_01.png` ($512 \times 185$) | **PASS** | Valid 4-axle chassis cutout |
| **Driver Cabin** | `operator_cabin..._1_cutout_01.png` ($465 \times 254$) | **PASS** | Valid lower cab cutout |
| **Wheels & Axles** | `wheels_tyres..._1_cutout_01.png` ($276 \times 276$) | **PASS** | Circular wheels touching ground $Y = 120.0$ |
| **Superstructure** | `superstructure..._1_cutout_01.png` ($512 \times 262$) | **FAIL** | Contains stray floating yellow bar at top-right requiring runtime clipPath mask |
| **Luffing Cylinder & Rod** | *None mapped (procedural 2D vector shapes)* | **MISSING** | Drawn via vector rectangles (`canvas.drawRRect`); no modular PNG loaded |
| **Main Outer Boom** | `telescopic_boom..._1_cutout_12.png` ($512 \times 112$) | **PASS** | Valid outer boom cutout |
| **Inner Telescopic Arm** | `telescopic_boom..._1_cutout_11.png` ($437 \times 112$) | **PASS** | Valid inner boom cutout |
| **Winch Drum & Pulley** | *None mapped (2D black line)* | **MISSING** | Cable drawn via 2D line (`canvas.drawLine`); no winch drum cutout loaded |
| **Hook Block Assembly** | `main_hoist_winch..._1_cutout_15.png` ($283 \times 477$) | **PASS** | Valid yellow pulley hook block cutout |
| **Outriggers** | `outrigger_stabilization..._1_cutout_01.png` ($489 \times 291$) | **FAIL** | Single combined cutout translated vertically; lacks horizontal beam extension |

---

## 2. ASSEMBLY CONNECTIVITY AUDIT

For each component, the required parent-child hierarchy and attachment points are documented:

1. **Carrier Chassis Frame (`crane_chassis`)**:
   - Parent: Vehicle root component ($Y = 120.0$ ground baseline).
   - Attachment: Root origin $(0, 0)$.
2. **Driver Cabin (`crane_cab`)**:
   - Parent: Carrier chassis.
   - Attachment: Front overhang offset ($+68 \cdot S, -108 \cdot S$).
3. **Wheel Assemblies (`crane_wheel`)**:
   - Parent: Carrier chassis.
   - Attachment: Axle offsets `[-128*S, -64*S, 64*S, 128*S]` touching $y = 0$.
4. **Slewing Upper Superstructure (`crane_superstructure`)**:
   - Parent: Slewing turntable ring.
   - Attachment: Slew pivot offset `cfg.primaryPivotDesignOffset[0]`.
   - Issue: Requires cropping/clean cutout to remove the top-right stray bar.
5. **Luffing Elevation Hydraulic Cylinder & Piston Rod**:
   - Parent: Slewing superstructure $\to$ Main outer boom.
   - Connection: Barrel base attached to superstructure deck pin $(10 \cdot S, -20 \cdot S)$; piston rod attached to outer boom underside pin.
   - Issue: Currently rendered as plain gray vector rectangles (`cylPaint` & `rodPaint`).
6. **Main Outer Boom (`crane_boom_base`)**:
   - Parent: Slewing superstructure.
   - Pivot: Rotates around boom foot pin $(-40 \cdot S, -30 \cdot S)$ along angle `-_boomPitchRad`.
7. **Inner Telescopic Arm Extension (`crane_boom_inner`)**:
   - Parent: Main outer boom.
   - Movement: Slides along outer boom vector by stroke `_boomExtensionRatio * 180.0`.
8. **Winch Drum & Wire Rope Assembly**:
   - Parent: Slewing superstructure rear / boom foot.
   - Attachment: Anchored at superstructure rear deck; cable guides to boom tip.
   - Issue: Currently rendered as a plain black 2D line without a winch drum cutout.
9. **Hook Block Assembly (`crane_hook_block`)**:
   - Parent: Winch cable tip.
   - Attachment: Rotates by `_boomPitchRad` to stay strictly vertical relative to world.
10. **Outrigger Stabilizer System**:
    - Parent: Carrier chassis front and rear side rails.
    - Attachment: Horizontal support beam telescopes outward; vertical hydraulic leg lowers pad to ground.
    - Issue: Currently translates a single outrigger cutout vertically.

---

## 3. REGENERATION & ASSET CORRECTION CANDIDATES

| Component | Current Status | Problem Description | Recommended Action |
| :--- | :---: | :--- | :--- |
| **Main Carrier Chassis** | **PASS** | Valid cutout (`road_driving..._1_cutout_01.png`) | **KEEP** |
| **Lower Driver Cabin** | **PASS** | Valid cutout (`operator_cabin..._1_cutout_01.png`) | **KEEP** |
| **Wheel Assemblies** | **PASS** | Valid cutout (`wheels_tyres..._1_cutout_01.png`) | **KEEP** |
| **Superstructure** | **FAIL** | Stray floating yellow bar at top-right requiring runtime clipPath mask | **CROP CLEAN / MAP ALTERNATE CUTOUT** |
| **Luffing Cylinder & Rod** | **MISSING** | Drawn procedurally with vector rectangles; no modular PNG loaded | **MAP CUTOUTS & CONNECT** |
| **Main Outer Boom** | **PASS** | Valid cutout (`telescopic_boom..._1_cutout_12.png`) | **KEEP** |
| **Inner Telescopic Arm** | **PASS** | Valid cutout (`telescopic_boom..._1_cutout_11.png`) | **KEEP** |
| **Winch Drum & Pulley** | **MISSING** | Cable is drawn as a plain black 2D line; no winch drum cutout loaded | **MAP CUTOUT & CONNECT** |
| **Hook Block Assembly** | **PASS** | Valid cutout (`main_hoist_winch..._1_cutout_15.png`) | **KEEP** |
| **Outrigger Beams & Legs** | **FAIL** | Single combined cutout translated vertically; lacks horizontal beam extension | **MAP SEPARATE BEAM & LEG** |

---

## 4. RUNTIME IMPLEMENTATION AUDIT (`mobile_crane_component.dart`)

The audit identified that defects originate from both missing asset mappings and simplified runtime Flame rendering:

1. **Asset Mapping Defects**: `GameAssetRepository` maps only 8 cutout IDs out of 510 available cutouts.
2. **Procedural Vector Fallbacks**: `mobile_crane_component.dart` uses plain canvas vector shapes for the luffing cylinder/rod and winch cable line instead of loading real PNG cutouts.
3. **Clipping Workarounds**: Runtime code includes a complex `supClip` path to mask out a stray artifact in `superstructure_1_cutout_01.png`.

---

## 5. RECOMMENDED STAGED CORRECTION SEQUENCE

1. **Phase 16.2.1**: Select clean, crop-free superstructure cutout from `components/` (e.g., `superstructure..._2_cutout_01.png`).
2. **Phase 16.2.2**: Map modular PNG cutouts in `GameAssetRepository` for `idCraneLuffingCylinder` and `idCraneLuffingPiston`. Implement dynamic collinear luffing cylinder forward kinematics in `mobile_crane_component.dart`.
3. **Phase 16.2.3**: Map `idCraneWinchDrum` in `GameAssetRepository` and render winch drum cutout at superstructure rear deck.
4. **Phase 16.2.4**: Map `idCraneOutriggerBeam` and `idCraneOutriggerLeg` to animate horizontal beam extension and vertical pad deployment independently.
5. **Phase 16.2.5**: Re-run static analysis and full automated test suite to verify 100% assembly connectivity.

---

## 6. AUTOMATED TEST & STATIC ANALYSIS OUTPUT

- **Static Analyzer (`flutter analyze`)**: `2 issues found` (2 pre-existing unused variable warnings in legacy stage tests; 0 issues in project application source code).
- **Automated Test Suite (`flutter test`)**: `300 / 300 tests passing` (100% pass rate).
- **Project Separation Confirmation**: Both Flutter project and asset processor remained 100% read-only and unchanged.
