# PHASE 15.2.2 — HEAVY HAUL TRACTOR + LOWBOY PRE-IMPLEMENTATION RUNTIME AUDIT

## 1. EXISTING HEAVY HAUL RUNTIME ARCHITECTURE

The current Heavy Haul + Lowboy Trailer system is located in:
- `lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart`
- `lib/game/components/vehicles/heavy_haul/heavy_haul_operator_input.dart`
- `lib/game/components/vehicles/vehicle_scale_config.dart` (`VehicleScaleConfig.heavyHaul`)
- `lib/data/repositories/game_asset_repository.dart` (`heavyHaulAssetIds`)
- `lib/game/world/construction_world.dart` (`_resolveHeavyHaulSprites()`)
- `lib/game/missions/mission_config.dart` (`mission07HeavyHaulTransport()`)

Currently, `HeavyHaulComponent` acts as a single articulated component containing locomotion physics, fifth-wheel articulation, loading ramps, and cargo tie-down logic.

---

## 2. REUSABLE METHODS & PHYSICAL STATE PRESERVATION

The following existing public API methods and physical state logic are fully functional and will be preserved:

| Method / Property | Purpose / Description | Preservation Status |
| :--- | :--- | :--- |
| `computeLowboyDeckWorld()` | Calculates exact world coordinates of trailer deck center | Preserved |
| `loadEquipmentCargo()` | Accepts equipment cargo onto lowboy deck when ramps deployed | Preserved |
| `toggleCargoSecuring()` | Toggles tie-down straps to secure equipment cargo | Preserved |
| `unloadEquipmentCargo()` | Unloads equipment cargo off lowboy deck when ramps deployed | Preserved |
| `restoreKinematicState()` | Restores articulation angle, ramp ratio, and cargo state for persistence | Preserved |
| `resetForWorldReset()` | Clears inputs, velocity, and resets vehicle to default transport pose | Preserved |
| `_rampDeployRatio` | Controls hydraulic loading ramp extension ($0.0$ to $1.0$) | Preserved |
| `_articulationAngleRad` | Fifth-wheel hitch rotation angle ($-0.45$ to $+0.45$ rad) | Preserved |
| `_linearVelocity` | Locomotion velocity with ramp speed-capping | Preserved |

---

## 3. MODULAR REFACTORING & ARCHITECTURE PLAN

To satisfy Phase 15.2.2 requirements without breaking Level 7 campaign logic or existing unit tests, the modular architecture will be structured into three clean classes:

1. **`HeavyHaulTractorComponent`**:
   - Encapsulates tractor frame, cabin, counterweight, mudguards, wheels (steer & rear tandem), fuel tank, exhaust stack, headlights, rear lights, side mirror, fifth-wheel coupling, and air tanks.
   - Local pivot origin: Fifth-wheel hitch pin $(1470.0, 840.0)$ on master reference canvas.

2. **`LowboyTrailerComponent`**:
   - Encapsulates trailer main frame, gooseneck, deck, landing leg, axle bogie, mudguard, tri-axle wheels, left/right loading ramps, ramp cylinder & piston, and tail lights.
   - Local pivot origin: Gooseneck kingpin pin $(1470.0, 840.0)$ on master reference canvas.

3. **`HeavyHaulComponent`** (Combination Controller):
   - Serves as the primary vehicle component registered with `VehicleManager` and `ConstructionWorld`.
   - Owns `HeavyHaulTractorComponent` and `LowboyTrailerComponent`.
   - Coordinates fifth-wheel articulation angle ($\theta \in [-0.45, +0.45]$ rad).
   - Manages locomotion physics, wheel rotation rates, ramp deployment, and cargo state.

---

## 4. BASELINE TEST & AUDIT METRICS

- **Static Analyzer (`flutter analyze`)**: `0 issues found` in project code.
- **Automated Test Suite (`flutter test`)**: `281 / 281 tests passing` (100% pass rate).
- **Frozen Levels (1–6)**: 100% preserved. Zero regressions.
