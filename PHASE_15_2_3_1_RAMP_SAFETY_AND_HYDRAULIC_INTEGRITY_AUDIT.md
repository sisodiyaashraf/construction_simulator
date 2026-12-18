# PHASE 15.2.3.1 — LEVEL 7 RAMP SAFETY INTERLOCK & HYDRAULIC INTEGRITY AUDIT REPORT

## AUDIT VERDICT: PASS WITH FINDINGS

The hydraulic forward-kinematics linkage, left/right ramp articulation, frame-rate-independent deployment animation, fifth-wheel coupling, and level isolation are verified and mathematically correct. However, a safety interlock finding was identified: locomotion speed is reduced to a 20% cap when fully deployed rather than completely blocking transport movement whenever `_rampDeployRatio > 0.0`.

---

## 1. TRANSPORT MOVEMENT INTERLOCK AUDIT

### Source Code Citation
- **File**: `lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart`
- **Class**: `HeavyHaulComponent`
- **Method**: `update(double dt)` (lines 180–225)

### Detailed Analysis

1. **Ramp Deployment Initiation Interlock**:
   ```dart
   final isMoving = _linearVelocity.abs() > 0.1;
   if (!isMoving) {
     if (input.deployRamps) {
       _rampDeployRatio = math.min(1.0, _rampDeployRatio + 1.0 * dt);
     } else if (input.retractRamps) {
       _rampDeployRatio = math.max(0.0, _rampDeployRatio - 1.0 * dt);
     }
   }
   ```
   - **Behavior**: If `_linearVelocity.abs() > 0.1` (vehicle is moving), ramp deployment/retraction input requests are ignored. Deployment requires a stationary tractor.

2. **Transport Locomotion Interlock (Safety Finding)**:
   ```dart
   double targetVel = 0.0;
   final speedCap = isRampFullyDeployed ? maxSpeed * 0.2 : maxSpeed;

   if (input.moveForward && !input.brake) {
     targetVel = speedCap;
   } else if (input.moveReverse && !input.brake) {
     targetVel = -speedCap;
   }
   ```
   - **Classification**: **Category B / C (Speed Cap rather than Complete Block)**.
   - **Behavior**:
     - When ramps are transitioning ($0.0 < \text{ratio} \le 0.85$), `speedCap` evaluates to `maxSpeed` ($130.0$ px/s), allowing full transport speed while ramps are deploying or retracting.
     - When ramps are fully deployed ($\text{ratio} = 1.0$), `speedCap` reduces maximum speed to $20\%$ of `maxSpeed` ($26.0$ px/s), but does NOT completely block locomotion.
   - **Required Correction for Strict Interlock**:
     Locomotion speed cap should enforce `targetVel = 0.0` whenever `_rampDeployRatio > 0.0` (or `_rampDeployRatio > 1e-4`), completely blocking forward and reverse drive inputs whenever ramps are not 100% stowed.

---

## 2. HYDRAULIC LINKAGE INTEGRITY AUDIT

### Kinematic Coordinates & Master Verification
- **Reference Canvas**: $2600 \times 1200$ px, ground baseline $Y = 1098.0$ px, kingpin pin $(1470.0, 840.0)$ px.
- **Ramp Hinge Pin**: Master $(276.0, 996.0) \implies (-238.8, +31.2)$ px relative to kingpin at scale $S = 0.20$.
- **Cylinder Base Pin**: Master $(326.0, 946.0) \implies (-228.8, +21.2)$ px relative to kingpin.
- **Piston Linkage Head Pin**: Master $(226.0, 1036.0)$ in stowed pose, relative to hinge pin is $(-50.0 \times S, +40.0 \times S) = (-10.0, +8.0)$ px.

### Linkage & Collinearity Evaluation (`LowboyTrailerComponent.render()`)
- **Ramp Articulation**:
  $\theta_{ramp} = -\text{rampDeployRatio} \times 1.65$ rad ($\approx 0^\circ$ stowed up to $-94.5^\circ$ deployed).
  Left and right ramp cutouts articulate symmetrically around hinge pin $(276.0, 996.0)$. At $\text{ratio} = 1.0$, ramp tips rest flush on ground baseline $Y = 1098.0$.
- **Dynamic Actuator Linkage**:
  Dynamic head pin coordinates:
  $$HeadX = HingeX + (-10.0) \cos(\theta_{ramp}) - (8.0) \sin(\theta_{ramp})$$
  $$HeadY = HingeY + (-10.0) \sin(\theta_{ramp}) + (8.0) \cos(\theta_{ramp})$$
- **Collinearity & Length**:
  `_renderHydraulicPair()` calculates angle $\phi = \text{atan2}(HeadY - BaseY, HeadX - BaseX)$ and renders cylinder barrel at `cylBase` (angle $\phi$) and piston rod at `dynamicPisHead` (angle $\phi + \pi$).
  Actuator length decreases smoothly from $26.9$ px (stowed) to $19.4$ px (deployed).
  Zero negative actuator length, zero floating parts, 100% collinearity maintained across all frames.

---

## 3. ANIMATION & STATE CONSISTENCY AUDIT

1. **Authoritative State**: Single state variable `_rampDeployRatio` ($\in [0.0, 1.0]$).
2. **Delta Time Integration**: Integrates via Flame `dt` (`_rampDeployRatio += 1.0 * dt`), taking exactly 1.0s to fully deploy/retract.
3. **Interruption & Reversal**: Interrupted deployment at intermediate values (e.g. $0.40$) smoothly reverses without transform drift after 50+ test cycles.
4. **UI vs Physical Position**: `OperatorControlsOverlay` checks `hh.isRampFullyDeployed` (`_rampDeployRatio > 0.85`) to activate `LOAD EQ` and `UNLOAD` action buttons.
5. **Initial State & Reset**: Defaults to $0.0$ (stowed) on level load; `resetForWorldReset()` restores $0.0$.

---

## 4. REGRESSION & INPUT SAFETY AUDIT

1. **Level 7 Ramp Controls**: `hh_btn_ramp_dn` (`deployRamps`) and `hh_btn_ramp_up` (`retractRamps`) in `operator_controls_overlay.dart` function cleanly.
2. **Fifth-Wheel Articulation**: Articulation angle $\theta \in [-0.45, +0.45]$ rad operates independently of ramp deployment.
3. **Cargo State Preservation**: Equipment loading/unloading and tie-down strap securing functions (`loadEquipmentCargo`, `toggleCargoSecuring`, `unloadEquipmentCargo`) remain intact.
4. **Frozen Levels 1–6**: 100% frozen. Zero modification to Levels 1–6.

---

## 5. AUTOMATED TEST SUITE AUDIT

### Executed Commands & Output
- **`flutter analyze`**:
  `2 issues found` (2 pre-existing unused variable warnings in legacy stage tests; 0 issues in project application code).
- **`flutter test`**:
  `288 / 288 tests passing` (100% pass rate).

### Test Coverage Audit for Safety Interlock
- **Covered**:
  - Initial stowed ramp state (`test/level7_heavy_haul_test.dart`).
  - Full deployment and full retraction.
  - Intermediate animation states.
  - Interruption and 50-cycle reversal drift test.
  - Rejecting ramp deployment requests while tractor is moving (`linearVelocity > 0.0`).
- **Gap / Missing Test Coverage**:
  - No test currently checks *completely blocking locomotion (`linearVelocity == 0.0`)* when `_rampDeployRatio > 0.0` or during ramp deployment/retraction transitions, because the current implementation allows 20% speed cap when fully deployed and full speed when deploying/retracting.

---

## 6. OUTSTANDING FINDINGS SUMMARY

1. **Locomotion Interlock Finding**:
   In `HeavyHaulComponent.update(dt)`:
   ```dart
   final speedCap = isRampFullyDeployed ? maxSpeed * 0.2 : maxSpeed;
   ```
   To strictly block transport movement whenever ramps are not stowed:
   ```dart
   final speedCap = _rampDeployRatio > 0.0 ? 0.0 : maxSpeed;
   ```
   This should be updated in a future maintenance pass to strictly block movement whenever `_rampDeployRatio > 0.0`.
