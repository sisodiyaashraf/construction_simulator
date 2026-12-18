# PHASE 15.2.4 — LOWBOY CARGO LOADING, UNLOADING & SECURING PRE-IMPLEMENTATION AUDIT

## 1. EXISTING CARGO ARCHITECTURE & METHOD AUDIT

A thorough inspection of `HeavyHaulComponent`, `LowboyTrailerComponent`, `HeavyHaulOperatorInput`, `OperatorControlsOverlay`, and cargo metadata JSONs was conducted.

### Audit Findings

1. **Existing Cargo Methods**:
   - `loadEquipmentCargo(ConstructionObjectPhysicalState equipment)`: Checks `isRampFullyDeployed` and sets `_isCargoLoaded = true`. Currently instantaneous.
   - `toggleCargoSecuring(bool secure)`: Checks `_isCargoLoaded` and sets `_isCargoSecured = secure`.
   - `unloadEquipmentCargo()`: Checks `isRampFullyDeployed`, `_isCargoLoaded`, and `!_isCargoSecured`, resetting cargo state. Currently instantaneous.
   - `computeLowboyDeckWorld()`: Calculates world position of lowboy deck center $(-90.8, +27.2)$ px from kingpin.

2. **Transferred Modular Cargo PNG Cutouts (`assets/images/vehicles/heavy_haul_lowboy/cargo/`)**:
   - `cargo_excavator_compact.png` ($1164 \times 220$, pivot: $(582.0, 110.0)$)
   - `cargo_steel_beams.png` ($396 \times 146$, pivot: $(198.0, 130.0)$)
   - `cargo_concrete_pipe.png` ($316 \times 210$, pivot: $(158.0, 193.0)$)

3. **Identified Deficiencies & Required Enhancements**:
   - **Cargo Selection**: `LowboyTrailerComponent` currently renders a fallback/generic excavator sprite regardless of selected cargo type. Need enum `LowboyCargoType` to support all three cargo types (`compactExcavator`, `steelBeams`, `concretePipe`).
   - **Loading & Unloading Sequences**: Instantaneous state toggle needs smooth ramp transition animation (`_cargoAnimProgress` from 0.0 to 1.0).
   - **Tie-Down Restraint Visuals**: Render custom tie-down straps anchored from trailer deck edges to top of cargo for all three cargo options.
   - **Transport Safety State Machine**: Enforce strict rule where unsecured cargo prevents transport movement even if ramps are stowed (`isTransportMovementAllowed = _rampDeployRatio <= 1e-4 && (!_isCargoLoaded || _isCargoSecured)`).

---

## 2. REUSABLE VS NEW CODE PLAN

| Feature / Method | Reusable / New | Implementation Strategy |
| :--- | :--- | :--- |
| `LowboyCargoType` | NEW | Enum defining `compactExcavator`, `steelBeams`, `concretePipe` |
| `selectedCargoType` | NEW | State property in `HeavyHaulComponent` & `LowboyTrailerComponent` |
| `loadEquipmentCargo()` | REUSED + ENHANCED | Smooth ramp transition + state validation |
| `unloadEquipmentCargo()` | REUSED + ENHANCED | Smooth ramp descent + state validation |
| `toggleCargoSecuring()` | REUSED | Preserved public API |
| `isTransportMovementAllowed` | ENHANCED | Blocks movement if ramps deployed OR cargo unsecured |
| Tie-Down Strap Rendering | ENHANCED | Renders dynamic yellow tie-down straps per cargo type |

---

## 3. BASELINE METRICS

- **Static Analysis (`flutter analyze`)**: `0 issues found` in project source code.
- **Automated Test Suite (`flutter test`)**: `289 / 289 tests passing` (100% pass rate).
- **Frozen Levels (1–6)**: 100% frozen. Zero regressions.
