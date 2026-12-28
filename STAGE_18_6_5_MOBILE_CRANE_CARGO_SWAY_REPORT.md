# STAGE 18.6.5 — MOBILE CRANE SUSPENDED CARGO SWAY REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Phase:** Stage 18.6.5  
**Status:** PASS — Complete

---

## 1. Original Rigid-Cargo Behavior

Previously in `MobileCraneComponent` and `MobileCraneV611WinchCableAndHook`:
- `_hookTop` was always strictly vertical directly beneath the boom-head lower sheave (`Vector2(botSheave.x, botSheave.y + cableLengthPx)`).
- `hookBlockPart`, `liftingHookPart`, `_cargo`, and `computeHookTipWorld()` had no horizontal pendulum response to crane acceleration, braking, or direction changes.

---

## 2. Damped Pendulum Sway Model & Limits

Implemented a stable, delta-time-safe damped pendulum model in `MobileCraneComponent`:
- **Equation:** $\ddot{\theta} = -\frac{0.65\, a_x}{L_{\text{eff}}} - 18.0\,\theta - 2.6\,\dot{\theta}$, where $L_{\text{eff}} = \max(80.0, \text{cableLengthPx} + 60.0)$ and $a_x = (v - v_{\text{prev}}) / \text{safeDt}$.
- **Sub-stepping:** Splits steps with $\text{safeDt} > 0.025\text{ s}$ into 2 sub-steps for frame-rate independence and unconditional stability up to `GameConstants.maxPhysicsDt` (`0.1s`).
- **Limits:**
  - `maxCargoSwayAngleRad = 0.18` rad ($\approx 10.3^\circ$)
  - `maxCargoSwayAngularVelRad = 1.2` rad/s
  - Soft boundary stop when hitting `±maxCargoSwayAngleRad`; snaps tiny sub-`1e-4` stationary residuals to `0.0`.
- **Reset & Release:** `resetCargoSway()` automatically resets `_cargoSwayAngleRad = 0.0` and `_cargoSwayAngularVelRad = 0.0` when `suspendedCargo == null`, in `restoreKinematicState()`, and in `resetForWorldReset()`.

### Cable / Hook / Cargo Attachment
In `MobileCraneV611WinchCableAndHook.updateCableRoute(...)` and `MobileCraneComponent.computeHookTipWorld()`:
- `_hookTop` swings along $(\sin\theta, \cos\theta) \cdot \text{cableLengthPx}$ from the boom-head lower sheave.
- `hookBlockPart`, `liftingHookPart`, and the suspended `_cargo` rect follow `_hookTop` and rotate by `-_cargoSwayAngleRad`, keeping the continuous wire rope, hanger, hook, and load visually connected at all angles.

---

## 3. Visual Previews & Inspection Findings

Rendered full-crane V6.1.5 previews in `verification/stage18_6_5/` (`1200×620`):
- `verification/stage18_6_5/01_stationary_cargo.png`: Vertical cable, hanger, hook, and suspended load at rest.
- `verification/stage18_6_5/02_swinging_acceleration.png`: Restrained backward swing under forward acceleration; wire rope, hook block, lifting hook, and cargo remain seamlessly connected.
- `verification/stage18_6_5/03_settled_after_stop.png`: Load returns cleanly to vertical equilibrium after braking.
- `verification/stage18_6_5/04_lowering_cargo.png`: Load remains attached at the hook while lowering the winch.
- `verification/stage18_6_5/05_cargo_released.png`: Hook and cable return cleanly to vertical rest after cargo release.

---

## 4. Verification Results

- **Focused Stage 18.6.5 Tests (`test/stage18_6_5_mobile_crane_cargo_sway_test.dart`):** **5/5 passed**
  - Stationary zero-oscillation start, acceleration lag response, forward-to-reverse transition, deceleration & stationary decay, max angle/angular-velocity bounds.
  - Lifting/lowering attachment, repeated `Fwd <-> Rev` boundedness, cargo release reset.
  - `0.0`, `-0.5`, `NaN`, `infinity`, and `5.0s` frame-spike `dt` safety.
  - Pause/resume freeze and `resetWorldSafely()` reset.
  - Full-crane V6.1.5 visual preview rendering.
- **Analyzer (`flutter analyze --no-pub`):** **0 errors** (2 pre-existing `unused_local_variable` warnings in `test/stage15_2_digging_deformation_test.dart:460` and `test/stage15_3_soil_collection_test.dart:703`).
- **Full Sequential Suite (`flutter test --no-pub --concurrency=1`):** **442/442 passed** (`All tests passed!`, 0 failed, 0 skipped) — verified before the preview-only framing update in `stage18_6_5_mobile_crane_cargo_sway_test.dart`, and `stage18_6_5_mobile_crane_cargo_sway_test.dart` re-ran **5/5 passed** after the preview framing update.

---

## 5. Files Changed & Limitations

- `lib/game/components/vehicles/mobile_crane/mobile_crane_component.dart`
- `lib/game/components/vehicles/mobile_crane/mobile_crane_v6_1_1_parts.dart`
- `test/stage18_6_5_mobile_crane_cargo_sway_test.dart` (new)
- `verification/stage18_6_5/*.png` (5 rendered previews)
- `STAGE_18_6_5_MOBILE_CRANE_CARGO_SWAY_REPORT.md` (new)

**Remaining limitations:** No physical-device testing was performed. All protected systems (Excavator, Dump Truck, Telehandler, Heavy Haul, Stage 18.6.1–18.6.4 behavior, 30-level campaign/rewards, Environment V2.1, disabled `BackhoeLoader`/`CementMixer`, asset processor, and rollback tags) remain untouched.
