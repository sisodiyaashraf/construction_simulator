# PHASE 15.2.2 — LEVEL 7 MODULAR HEAVY HAUL TRACTOR + LOWBOY FLAME ARCHITECTURE IMPLEMENTATION REPORT

## 1. INITIAL RUNTIME AUDIT SUMMARY

Before modifying Flame vehicle components, a read-only audit was conducted and documented in `PHASE_15_2_2_PRE_IMPLEMENTATION_RUNTIME_AUDIT.md`.

Key audit findings:
- The existing `HeavyHaulComponent` API, locomotion physics, fifth-wheel articulation bounds ($-0.45$ to $+0.45$ rad), ramp deployment controls ($0.0$ to $1.0$), cargo tie-down logic, and persistence interfaces were intact and fully reusable.
- The 32 transferred PNG cutouts from `assets/images/vehicles/heavy_haul_lowboy/` were structured into tractor, trailer, wheels, hydraulics, details, and cargo categories.
- Master reference canvas coordinates ($2600 \times 1200$, ground line $Y = 1098.0$, hitch/kingpin pin $(1470.0, 840.0)$) provided the exact 2D orthographic placement for every component.

---

## 2. REUSED EXISTING METHODS & CLASSES

The following existing public API methods and physical state properties were fully preserved without breaking changes:

- `computeLowboyDeckWorld()`: Calculates exact world coordinates of trailer loading deck center.
- `loadEquipmentCargo()`: Accepts equipment cargo onto lowboy deck when loading ramps are deployed.
- `toggleCargoSecuring()`: Engages tie-down straps to secure cargo for transport.
- `unloadEquipmentCargo()`: Discharges equipment cargo off lowboy deck when ramps are deployed.
- `restoreKinematicState()`: Restores articulation angle, ramp deploy ratio, and cargo state for persistence.
- `resetForWorldReset()`: Resets inputs, velocity, and articulation angle to default straight transport pose.
- `_rampDeployRatio`: Governs hydraulic ramp deployment and caps drive speed at 20% max speed when ramps are down.
- `_articulationAngleRad`: Governs fifth-wheel hitch rotation angle ($-0.45$ to $+0.45$ rad).

---

## 3. NEW AND MODIFIED FILES

| File Path | Action | Description |
| :--- | :--- | :--- |
| `PHASE_15_2_2_PRE_IMPLEMENTATION_RUNTIME_AUDIT.md` | Created | Pre-implementation runtime audit record |
| `lib/game/components/vehicles/heavy_haul/heavy_haul_tractor_component.dart` | Created | Modular Flame component for Heavy Haul Tractor Truck |
| `lib/game/components/vehicles/heavy_haul/lowboy_trailer_component.dart` | Created | Modular Flame component for Lowboy Equipment Trailer |
| `lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart` | Modified | Articulated combination controller coordinating tractor and trailer |
| `lib/game/world/construction_world.dart` | Modified | Updated `_resolveHeavyHaulSprites()` to supply modular sprites |
| `test/level7_heavy_haul_test.dart` | Modified | Expanded unit & geometry test suite for modular tractor + lowboy |
| `PHASE_15_2_2_HEAVY_HAUL_LOWBOY_MODULAR_FLAME_ARCHITECTURE_REPORT.md` | Created | Final completion report |

---

## 4. COMPONENT HIERARCHY & ASSET-TO-COMPONENT MAPPING

```
HeavyHaulComponent (Articulated Combination Controller)
├── HeavyHaulTractorComponent (Pivoted at Fifth Wheel Hitch (1470.0, 840.0))
│   ├── heavy_haul_tractor_chassis.png (Tractor frame rail)
│   ├── heavy_haul_driver_cabin.png (Sleeper driver cabin)
│   ├── heavy_haul_counterweight.png (Ballast block)
│   ├── heavy_haul_fifth_wheel.png (Fifth wheel coupling plate)
│   ├── heavy_haul_front_mudguard.png (Steer axle mudguard)
│   ├── heavy_haul_rear_mudguard.png (Tandem axle mudguard)
│   ├── heavy_haul_fuel_tank.png (Aluminum fuel tank)
│   ├── heavy_haul_exhaust_stack.png (Vertical exhaust pipe)
│   ├── heavy_haul_headlights.png (Front lamp assembly)
│   ├── heavy_haul_rear_lights.png (Tail light assembly)
│   ├── heavy_haul_side_mirror.png (Cab side mirror)
│   ├── heavy_haul_air_tanks.png (Brake air reservoirs)
│   ├── heavy_haul_front_wheel.png (Steer wheel instance)
│   ├── heavy_haul_rear_wheel_01.png (Rear tandem wheel 1)
│   └── heavy_haul_rear_wheel_02.png (Rear tandem wheel 2)
└── LowboyTrailerComponent (Pivoted at Gooseneck Kingpin (1470.0, 840.0), Rotates by -articulationAngleRad)
    ├── lowboy_trailer_gooseneck.png (Gooseneck coupler)
    ├── lowboy_trailer_deck.png (Structural drop deck)
    ├── lowboy_trailer_main_frame.png (Main I-beam frame)
    ├── lowboy_trailer_landing_leg.png (Support landing gear)
    ├── lowboy_trailer_axle_bogie.png (Tri-axle bogie frame)
    ├── lowboy_trailer_mudguard.png (Tri-axle wheel arch mudguard)
    ├── lowboy_trailer_wheel_01.png (Tri-axle wheel 1)
    ├── lowboy_trailer_wheel_02.png (Tri-axle wheel 2)
    ├── lowboy_trailer_wheel_03.png (Tri-axle wheel 3)
    ├── lowboy_trailer_ramp_left.png (Left hydraulic loading ramp)
    ├── lowboy_trailer_ramp_right.png (Right hydraulic loading ramp)
    ├── lowboy_trailer_ramp_cylinder.png & piston.png (Ramp hydraulic actuators)
    ├── lowboy_trailer_tail_lights.png (Rear trailer lights)
    └── Equipment Cargo (cargo_steel_beams, cargo_concrete_pipe, cargo_excavator_compact)
```

---

## 5. PIVOT, COORDINATE & FIFTH-WHEEL ARTICULATION IMPLEMENTATION

1. **Master Reference Coordinate System**:
   - Master canvas size: $2600 \times 1200$ px.
   - Ground baseline: $Y = 1098.0$ px.
   - Fifth-Wheel Hitch & Gooseneck Kingpin pin: $(1470.0, 840.0)$ px.
   - Master scale factor: $S = 0.20$.

2. **Fifth-Wheel Coupling Kinematics**:
   - The tractor component is rendered relative to the hitch pin origin $(0, -51.6)$ px on the ground line.
   - The trailer component is translated to the hitch pin origin and rotated by $-\theta$ where $\theta = \text{articulationAngleRad} \in [-0.45, +0.45]$ rad ($\approx \pm 25.8^\circ$).
   - Verified zero joint separation across 0° (straight transport), -18° (left turn), +18° (right turn), and maximum bounds.

---

## 6. MOVEMENT & VEHICLE CONTROL

- **Tractor Locomotion**: The tractor acts as the primary driven vehicle. Forward, reverse, acceleration, deceleration, and braking control the combination seamlessly.
- **Trailer Trailing**: Wheel rotation rates (`truckWheelAngleRad`, `trailerWheelAngleRad`) update proportionally with distance traveled.
- **Ramp Speed Cap**: When loading ramps are deployed (`_rampDeployRatio > 0.85`), locomotion speed is capped at 20% of `maxSpeed` for safety.

---

## 7. LEVEL ISOLATION & FROZEN LEVEL REGRESSION RESULTS

- **Level 7 Isolation**: `HeavyHaulComponent` instantiates only the Heavy Haul Tractor + Lowboy combination. Unrelated vehicles remain unmounted during Level 7.
- **Frozen Levels 1–6 Regression**: All unit tests for Excavator (Levels 1–3), Dump Truck (Level 4), Telehandler (Level 5), and Backhoe Loader (Level 6) remain 100% functional.

---

## 8. AUTOMATED TESTING & STATIC ANALYSIS RESULTS

- **Static Analyzer (`flutter analyze`)**: `0 issues found` in project code.
- **Automated Test Suite (`flutter test`)**: `285 / 285 tests passing` (100% pass rate).

---

## 9. KNOWN LIMITATIONS & REMAINING WORK FOR PHASE 15.2.3

- **Phase 15.2.2 Boundary Satisfied**: Modular tractor & trailer Flame components, pivot coordinate transformations, fifth-wheel articulation, and coordinated locomotion physics are fully implemented and verified.
- **Remaining for Phase 15.2.3**: Interactive ramp deployment touch controls, equipment cargo drive-on/drive-off loading mechanics, tie-down securing UI, and Level 7 mission objective completion logic.
