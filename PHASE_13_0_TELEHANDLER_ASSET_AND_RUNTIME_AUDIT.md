# PHASE 13.0 — TELEHANDLER EXISTING ASSET AND IMPLEMENTATION AUDIT

**Project**: `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor (Read-Only Reference)**: `C:\Users\sk\Desktop\construction_asset_processor`  
**Audit Date**: 2026-12-16  
**Status**: Read-only audit complete. No Flutter code, Dart tests, assets, or processor files were modified.

---

## 1. Executive Summary

While Level 5 Telehandler gameplay logic, mission objectives, physics bounds, and kinematic math are wired cleanly in `ConstructionWorld`, `MissionConfig.mission05TelehandlerSite()`, `VehicleManager`, and `TelehandlerComponent`, **its visual asset pipeline and rendering implementation are nowhere near the Excavator or Phase 12 Dump Truck quality bar**:

- **Zero usable orthographic side-view chassis/body, driver cabin, wheel arch/mudguard, or counterweight sprites exist** in either Flutter assets (`743` files, `54,052,993` bytes) or the Asset Processor outputs (`20` masters, `719` cutouts).
- **The runtime renderer falls back to crude flat procedural Canvas rectangles/polygons** (`Color(0xFFE6A122)` trapezoid hull + `Canvas.drawRRect` box cabin + flat `drawRRect` stick boom-lift cylinder) because `idTelehandlerChassis` and `idTelehandlerCab` point to wrong stabilizer sub-parts (`unresolved_isolated_sprite`).
- **The remaining mapped sub-parts (`boom_base`, `boom_inner`, `fork_carriage`, `outrigger`) have 3/4 oblique perspective, baked multi-part combinations, boxed frame borders, or extreme low resolution (`53–112 px`)** — and `telehandler_boom_inner` (`127x53`) is stretched **1.72× horizontally** at runtime (`215x52`).
- **Only the side-view wheel (`telehandler_wheel_movement_cutout_01.png` / `_02.png`, `219x220` RGBA), extended hydraulic cylinder (`cutout_35`, `251x52`), and minor warning/light details (`ground_contact_20..27`) are clean orthographic side-view assets.**

---

## 2. Complete Telehandler Asset Inventory

### 2.1 Directory & Bundle Totals
- **Flutter asset tree (`assets/images/vehicles/telehandler/`)**: **`743` PNG files (`54,052,993` bytes)**:
  - `components/`: `722` RGBA PNG cutouts
  - `masters/`: `21` RGBA PNG sheets (`20` processed at `1280x720`, `1` `2720x1530` sheet in `masters/`)
- **Flutter `pubspec.yaml` (`lines 56-69`)**: Only **`14` explicit files** from `telehandler/components/` are declared for bundling — including `7` legacy Phase 4.2 files (`engine_exhaust...cutout_01`, `steering_system...cutout_09`, `telescopic_boom...cutout_30`, `wheel_movement_cutout_05`, `fork_carriage...cutout_19`, `outriggers...cutout_09`, `ground_contact...cutout_04`/`16`) that are either unused or wrong.
- **Asset Processor (`C:\Users\sk\Desktop\construction_asset_processor\output\prepared_sprites\telehandler\`)**:
  - `reports/TELEHANDLER_ASSET_REPORT.md` & `reports/telehandler_manifest.json` (`also copied into assets/metadata/vehicles/telehandler/`)
  - `20` master packs (`1344x756` or `2720x1530` originals downscaled to `1280x720`), `719` extracted cutouts (`game_ready/` capped at `512 px`), `17` Gemini sparkles stripped.
  - Raw inputs at `C:\Users\sk\Downloads\construction vehicle\Telehandler assets\` contain the exact same `20` multi-object / animation collage sheets (no clean single-pose high-resolution orthographic vehicle master exists).

### 2.2 Detailed Inspection of Currently Registered & Candidate Assets

| Asset ID / Role | Current Path (`assets/images/vehicles/telehandler/components/...`) | Dimensions & Size | Mode & Alpha / Halo / Clip | Orientation & Visual Content | Isolation & Reference Match |
|---|---|---:|---|---|---|---|
| `idTelehandlerChassis` *(unresolved)* | `telehandler_ground_contact_animation_cutout_16.png` | `176 × 70` (`23,356 B`) | `RGBA`, `a0=38.9%`, `a255=53.6%`, `halo=0.00%`, `clipped=False` | Slight 3/4 view of a **stabilizer footpad**, NOT a chassis | Isolated pad, **completely wrong identity** (`unresolved_isolated_sprite` in repo) |
| `idTelehandlerCab` *(unresolved)* | `telehandler_ground_contact_animation_cutout_04.png` | `84 × 288` (`39,290 B`) | `RGBA`, `a0=33.3%`, `a255=62.8%`, `halo=0.00%`, `clipped=False` | Isometric vertical **yellow stabilizer leg post**, NOT a cabin | Isolated post, **completely wrong identity** (`unresolved_isolated_sprite` in repo) |
| `idTelehandlerBoomBase` | `telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_01.png` | `221 × 87` (`34,823 B`) | `RGBA`, `a0=47.3%`, `a255=47.6%`, `halo=0.00%`, `clipped=False` | Right-facing outer boom casing, **noticeable 3/4 oblique collar & lug depth** | Isolated sub-part, **low resolution (`221x87`) & 3/4 perspective** |
| `idTelehandlerBoomInner` | `telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_03.png` | `127 × 53` (`11,010 B`) | `RGBA`, `a0=38.6%`, `a255=54.3%`, `halo=0.00%`, `clipped=False` | Dark-grey inner beam tube with **3/4 perspective**; lacks boom head | Isolated tube, **too short (`127x53`), stretched `1.72×` horizontally (`215x52`) at runtime** |
| `idTelehandlerForkCarriage` | `telehandler_fork_carriage_fork_tines_tilting_and_load_lifting_animation_cutout_12.png` | `156 × 112` (`27,157 B`) | `RGBA`, `a0=76.4%`, `a255=16.4%`, `halo=0.00%`, `clipped=False` | Yellow carriage + twin black fork tines in **strong 3/4 perspective** | **Combined** (carriage + tines baked together), 3/4 oblique view |
| `idTelehandlerFrontWheel` & `idTelehandlerRearWheel` | `telehandler_wheel_movement_cutout_02.png` | `219 × 220` (`94,602 B`) | `RGBA`, `a0=35.6%`, `a255=60.7%`, `halo=0.00%`, `clipped=False` | **True circular 2D orthographic side-view** tyre + yellow rim (hollow center lug area) | Clean isolated circular tyre; `wheel_movement_cutout_01.png` (`219x220`, `95,686 B`) includes complete bolted hub center |
| `idTelehandlerOutrigger` | `telehandler_outriggers_animation_cutout_04.png` | `164 × 275` (`80,133 B`) | `RGBA`, `a0=70.8%`, `a255=19.9%`, `halo=0.00%`, `clipped=False` | Deployed stabilizer leg + hydraulic ram from **boxed sprite-sheet panel** (`3/4` angle) | **Border panel box outline & cropped left mount wall**; obscured by flat chassis hood at rest |
| Candidate: `wheel_movement_cutout_01.png` *(unregistered)* | `telehandler_wheel_movement_cutout_01.png` | `219 × 220` (`95,686 B`) | `RGBA` clean (`halo=0.00%`) | **True circular 2D side-view** tyre + yellow rim + **complete bolted hub** | Clean isolated complete wheel; best wheel sprite in pack (`3.0×` resolution vs `72 px` in-game render) |
| Candidate: `telescopic_boom...cutout_35.png` *(bundled, unused)* | `telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_35.png` | `251 × 52` (`22,132 B`) | `RGBA`, `a0=61.0%`, `halo=0.00%`, `clipped=False` | **Side-view extended hydraulic cylinder + chrome piston rod** | Isolated clean cylinder (currently ignored by runtime `Canvas.drawRRect` sticks; `cutout_08` `183x55` is retracted barrel) |
| Candidate: `telescopic_boom...cutout_05.png` *(unused)* | `telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_05.png` | `101 × 95` (`21,951 B`) | `RGBA`, `a0=50.7%`, `halo=0.00%`, `clipped=False` | Boom head / quick-coupler adapter | **3/4 oblique perspective** |
| Candidate: `ground_contact...cutout_20,21,26,27` *(unused)* | `telehandler_ground_contact_animation_cutout_{20,21,26,27}.png` | `77×84` to `157×83` (`15–25 KB`) | `RGBA`, `halo=0.00%`; `cutout_20` has `a0=2.4%` soft glow | Red tail light, glowing work light, striped bumper plate, amber roof beacon | Clean small detail cutouts (`20`/`27` carry wide semi-transparent glow halo); useful auxiliary lights if matched in style |
| Whole-machine sheets *(unusable as modular parts)* | `telehandler_driving_and_suspension_animation_1_cutout_{01..11}.png`, `..._2_cutout_{01..06}.png` | `193×101` to `315×155` | `RGBA`, `clip=True` on `_2_cutout_01..06` and `_1_cutout_07` | Full baked whole-telehandler animation frames (`cab+chassis+boom+wheels+forks`) | **Combined whole-vehicle frames**, low resolution, slight 3/4 cab angle, NOT modular |

---

## 3. Required Telehandler Component Inventory & Classification

| Required Component | Classification | Audit Basis / Findings |
|---|---|---|
| **Main chassis and vehicle body** | **MISSING** | Only stabilizer footpads or tiny baked whole-machine frames exist; runtime draws a flat solid-orange Canvas polygon (`bodyPath`). |
| **Driver cabin** | **MISSING** | No isolated side-elevation cabin sprite exists (`idTelehandlerCab` points to a stabilizer post; runtime draws a grey/blue `drawRRect`). |
| **Front and rear tyres** | **APPROVED** *(minor note: swap `_02` -> `_01` or pair with hub `_05`)* | `telehandler_wheel_movement_cutout_01.png` (`219×220`) & `_02.png` (`219×220`) are genuine orthographic circular 2D side-view tyres (`halo=0.00%`, unclipped). Notice `_01` includes the bolted hub center cleanly. High-res (`1000+ px`) regeneration optional only for visual parity with Dump Truck (`1982×1982`). |
| **Wheel arches or mudguards** | **MISSING** | No isolated wheel-arch/fender sprites exist in any of the 20 packs. |
| **Telescopic boom base** | **NEEDS REPAIR** | `boom...cutout_01.png` (`221×87`) uses a **3/4 perspective collar** and low resolution (`180.8 px` rendered from `221 px` master). Should be replaced/regenerated as crisp high-res orthographic 2D side view matching Dump Truck art quality. |
| **Extending boom section** | **NEEDS REPAIR** | `boom...cutout_03.png` (`127×53`) has **3/4 perspective**, is low-res (`127×53`), lacks length for full extension (`156 px` stroke), and is stretched `1.72×` horizontally by `telehandler_component.dart:431`. |
| **Boom head and attachment connection** | **NEEDS REPAIR** *(or MISSING in pure 2D)* | `boom...cutout_04.png` (`119×65`) & `cutout_05.png` (`101×95`) exist on disk (`unregistered`) but show **3/4 oblique perspective** and low resolution. |
| **Fork carriage** | **NEEDS REPAIR** | `fork_carriage...cutout_12.png` (`156×112`) is in **3/4 perspective** and **combined** with the fork tines; pure carriage cutouts (`_01`, `_07`) are heavily 3/4 isometric. |
| **Fork pair** | **NEEDS REPAIR** | `fork_carriage...cutout_08.png` (`132×106`) / `_12.png` (`156×112`) show twin forks in **3/4 perspective** rather than a crisp orthographic 2D side-view L-profile fork tine assembly. |
| **Counterweight** | **MISSING** | Only visible baked into tiny `315×155` whole-vehicle driving frames; no isolated counterweight sprite exists (can be integrated into a unified orthographic chassis/counterweight master or separated like Dump Truck). |
| **Headlights and rear lights** | **NEEDS REVIEW** | `ground_contact_animation_cutout_20, 21, 26, 27` provide small isolated red tail light, amber work light, and roof beacon (`2.4%` transparent margin around glow in `_20`), but **not yet verified against a unified high-res Telehandler master reference**. |
| **Other visible exterior details** (Boom lift cylinder, Outriggers, Exhaust/Mirror) | **NEEDS REPAIR / NEEDS REVIEW** | • **Boom hydraulic cylinder**: `cutout_08` (`183×55`) / `cutout_35` (`251×52`) / `cutout_11,13` exist and are orthographic (`currently unused`; runtime draws flat `drawRRect` sticks).<br>• **Outriggers**: `outriggers_animation_cutout_04.png` (`164×275`) has a **panel box outline**, clipped left bracket edge, and 3/4 angle (`cutout_09..14` have cleaner individual links).<br>• **Exhaust / mirror / vents**: Only baked in low-res whole-vehicle frames — missing as clean high-res parts. |

---

## 4. Existing Runtime Implementation Findings & Previous Defects

Verified directly in source files and existing screenshots (`verification/phase4_2/screenshots/06_vehicle_telehandler.png`, `verification/phase4_3/screenshots/04_telehandler_rest.png` & `05_telehandler_articulated.png`, `verification/phase4_4/screenshots/05_telehandler_rest.png` & `06_telehandler_extended.png`):

1. **Broken Legacy Phase 4.2 Mapping (`06_vehicle_telehandler.png`)**:
   - Before Phase 4.3 gating, `Telehandler` rendered an internal diesel engine (`engine_exhaust...cutout_01`), a 3D differential steering axle (`steering_system...cutout_09`), an 8-frame tiled boom sheet (`cutout_30`), and flat wheel hub (`cutout_05`) with zero chassis or cab.
2. **Crude Canvas Placeholder Body/Cab (`telehandler_component.dart:324-377`, `05_telehandler_rest.png`)**:
   - `_resolveTelehandlerSprites()` (`construction_world.dart:1316-1318`) calls `isResolvedIsolatedAsset(id)` which returns `false` for `idTelehandlerChassis` and `idTelehandlerCab` (`unresolved_isolated_sprite`).
   - Consequently `chassisSprite == null && cabSprite == null`, triggering the `else` fallback (`telehandler_component.dart:335-377`): a flat untextured solid-orange `Path` polygon, a grey `RRect` cab, and a flat translucent blue `RRect` window — visually jarring next to textured Excavator & Dump Truck sprites.
3. **Hardcoded Flat Geometry & Disconnected Hydraulic Sticks (`telehandler_component.dart:398-417`, `06_telehandler_extended.png`)**:
   - Boom pitch hydraulic cylinder is drawn as two `Canvas.drawRRect` flat bars (`#2C3038` + `#E0E0E0`) with manual rotation `_boomPitchRad * 0.72` and linear rod slide `36 + _boomPitchRad * 42` instead of a true upper/lower pivot solve using barrel + chrome rod sprites (like `DumpTruckHoistComponent`). In `06_telehandler_extended.png`, the cylinder pokes visibly across the middle of the flat orange hood unconnected to the boom lug.
   - Carried payload (`telehandler_component.dart:459-471`) draws a plain solid brown/grey rectangle instead of actual pallet/rebar sprites.
4. **Non-Uniform Sprite Stretching (`telehandler_component.dart:427-442`)**:
   - `innerBoomSprite` (`127×53`, aspect `2.396:1`) is rendered into `Vector2(215 * scale, 52 * scale)` (`aspect 4.135:1`) — a **`1.72×` horizontal stretch**.
   - `baseBoomSprite` (`221×87`, `2.540:1`) is rendered into `226×88` (`2.568:1`), and `outriggerSprite` (`164×275`, boxed panel frame) is rendered into `44×74`.
5. **Monolithic Single-Canvas `render()` Architecture (`telehandler_component.dart:277-509`)**:
   - Unlike the Phase 12 Dump Truck (`DumpTruckComponent` + dedicated `PositionComponent` / `SpriteComponent` hierarchy driven by `DumpTruckGeometrySpec`), Telehandler draws everything imperatively inside one 230-line `render()` override with magic pixel offsets (`-154*scale`, `-52*scale`, `225*scale`).
   - Also lacks deferred high-res loading wiring in `ConstructionGame.onLoad()` (`lines 324-334`) and `ConstructionWorld.ensureVehicleAssetsReady()` (`lines 1258-1270`), which currently only defer `dumpTruckAssetIds`.
6. **HUD Control Pad Issues (`lib/game/components/ui/operator_controls_overlay.dart:540-692`)**:
   - **No `BRAKE` button**: `TelehandlerComponent.isBraking` and `TelehandlerOperatorInput.isBraking` exist, but `_buildTelehandlerControlPads()` provides only `REV`, `FWD`, and `STAB` on the left pad (`unlike Dump Truck's REV / FWD / BRAKE`).
   - **Outrigger toggle latch (`lines 578-583`)**: `th_btn_outrigger` sets `isDeployingOutriggers` or `isRetractingOutriggers` on `pressed == true` without resetting on release (`pressed == false`), keeping one flag permanently `true` after tap.
7. **On-Disk Asset Bloat (`assets/images/vehicles/telehandler/`)**:
   - **743 files (`54.05 MB`)** sit in `assets/images/vehicles/telehandler/` while only **8** definitions are registered in `GameAssetRepository` and **14** files listed in `pubspec.yaml` (`7` of which are obsolete Phase 4.2 files).

---

## 5. Missing & Unsatisfactory Assets Requiring Generation (Matched Against Orthographic Reference Standard)

To bring Telehandler to Dump Truck Phase 12 visual parity (true 2D right-facing orthographic side elevation with transparent RGBA cutouts derived from one cohesive high-resolution master design, e.g., `~2500–3000 px` width):

1. **Complete Orthographic Side-View Telehandler Master Reference Sheet (`1` new master reference)** — right-facing 2D side profile matching the Excavator / Dump Truck bold-outline shaded construction vector-illustration style, used to align every component (`worldScale` + `master_pivots.json`).
2. **Main Chassis & Vehicle Body (`MISSING`)** — isolated contoured yellow lower engine hood, dark-grey steel main chassis rail/skirt, rear counterweight housing, rear exhaust stack cutout, and wheel wells (with wheels, boom, and cab removed).
3. **Driver Cabin (`MISSING`)** — isolated side-view ROPS cab with transparent/tinted glass windows, door handle, side mirror, roof beacon boss, and seat silhouette cleanly matching chassis mounts.
4. **Wheel Arches / Mudguards (`MISSING` if not baked into chassis body)** — dark-grey side-view front & rear mudguards/arches framed cleanly around front and rear tyres.
5. **Orthographic Telescopic Boom Base (`NEEDS REPAIR`)** — pure 2D flat side elevation of the outer yellow boom housing with clear rear chassis pivot pinhole, lower lift-cylinder clevis lug, and straight rectangular front collar (no 3/4 depth face).
6. **Orthographic Extending Inner Boom + Boom Head (`NEEDS REPAIR`)** — pure 2D side-view inner telescopic arm (`sufficient length so 100% extension stays nested inside outer boom without stretching`) + bolted quick-coupler boom head attachment block.
7. **Orthographic Boom Lift Hydraulic Cylinder (`barrel + piston rod`)** — either clean orthographic two-piece barrel + chrome rod cropped/scaled at high resolution (replacing `cutout_08`/`cutout_35` at uniform thickness) matching `DumpTruckHoistComponent` articulation style.
8. **Orthographic Fork Carriage & Fork Pair (`NEEDS REPAIR`)** — flat 2D side-elevation L-shaped fork carriage + fork tines (`plus optional separate fork pair & carriage if carriage tilts around head pin`), replacing the 3/4 oblique `cutout_12`.
9. **Orthographic Outrigger Stabilizer (`NEEDS REPAIR`)** — clean isolated unboxed side-view stabilizer leg & footpad (`optional separated upper bracket + pivoted leg + footpad`) without sprite-sheet panel borders.
10. **Auxiliary Exterior Details (`optional/polish`)**: Side-view counterweight detail plate, work light/tail light, beacon, and high-res wheels (`upgrade 219×220 -> ~1000+ px orthographic wheel + rim/hub if desired for crisp zoom parity, though existing cutout_01 `219×220` already passes geometry/orientation checks`).

---

## 6. Recommended Sequence

### Phase A — Asset Creation & Processor Pipeline (`construction_asset_processor`)
1. Generate/author a cohesive right-facing **2D orthographic Telehandler master reference** (`no 3/4 angle, right-facing, circular side wheels, JCB/CAT-style bold shaded illustration matching Dump Truck & Excavator`).
2. Extract & isolate transparent RGBA sprites for:
   - `telehandler_chassis.png` (main frame, rear counterweight, engine hood, wheel arches)
   - `telehandler_cabin.png` (side-elevation ROPS cabin)
   - `telehandler_boom_base.png` (orthographic outer boom)
   - `telehandler_boom_inner.png` (orthographic inner telescopic boom + head)
   - `telehandler_fork_carriage.png` (orthographic side-view carriage + fork tines)
   - `telehandler_hoist_cylinder.png` (hydraulic lift barrel + piston rod)
   - `telehandler_outrigger.png` (unboxed orthographic stabilizer leg + pad)
   - `telehandler_wheel.png` (verify whether to keep clean `telehandler_wheel_movement_cutout_01.png` `219×220` or extract high-res matching front/rear tyre)
   - `telehandler_lights_details.png` / beacon (if separated)
3. Validate alpha (`halo = 0%`, zero border clipping, zero white/checkerboard pixels), compute `telehandler_manifest.json` + `assembly_pivots.json`, and generate assembly compatibility preview composites BEFORE any Flutter transfer.

### Phase B — Safe Asset Transfer & Flutter Modular Refactor (`construction_simulator`)
1. Copy approved modular sprites + metadata cleanly into structured folders under `assets/images/vehicles/telehandler/` (`body/`, `wheels/`, `boom/`, `attachments/`, `details/`, `metadata/`) without touching existing Excavator, Dump Truck, or other vehicles; update `pubspec.yaml` and clean dead Phase 4.2 registrations.
2. Register unique asset IDs in `GameAssetRepository` (including SHA-256 metadata) and wire `ConstructionWorld._resolveTelehandlerSprites()` + `ensureVehicleAssetsReady()`.
3. Refactor `TelehandlerComponent` using the Dump Truck Phase 12 modular child-rig pattern (`telehandler_parts.dart` + `TelehandlerGeometrySpec`):
   - `TelehandlerChassisComponent`
   - `TelehandlerCabinComponent`
   - `TelehandlerFrontWheelComponent` & `TelehandlerRearWheelComponent` (independent rotation)
   - `TelehandlerBoomBaseComponent` (pivoted at rear chassis boom pin)
   - `TelehandlerBoomInnerComponent` (translating cleanly along outer boom axis, unstretched)
   - `TelehandlerForkCarriageComponent` (hinged at inner boom head pin, tilting via `_forkTiltRad`, carrying real pallet/rebar visuals)
   - `TelehandlerBoomCylinderComponent` (two-part hydraulic barrel + piston rod anchored accurately between chassis lower lug & boom upper lug)
   - `TelehandlerOutriggerComponent` (articulated ground deployment cleanly touching `y = 0` without passing through hood)
4. Preserve all existing `TelehandlerComponent` kinematics (`computeForkTipWorld()`, `restoreKinematicState()`, `isOutriggerDeployed`, `calculateLoadMoment()`, pickup/placement hitboxes, save/restore JSON) so **Level 5 end-to-end objectives keep passing**.
5. Polish `_buildTelehandlerControlPads()` (`add BRAKE control if appropriate, fix outrigger hold/toggle flag cleanup`) and verify on tests + physical `RMX5110`.

---

## 7. Level 5 Campaign Readiness & Isolation Check

Verified directly in `lib/game/missions/mission_config.dart:417-545`, `lib/game/missions/mission_registry.dart:28`, `lib/game/world/construction_world.dart:1169-1255`, and `lib/game/components/vehicles/vehicle_manager.dart:102-137`:

- **Dedicated Level 5 assignment**: `MissionConfig.mission05TelehandlerSite()` (`missionId: 'telehandler_site_05'`, `missionNumber: 5`, `LEVEL 5 — TELEHANDLER`) defines an 8-objective sequential chain (`m5_obj_1_familiarization` through `m5_obj_8_challenge_park`) using `brick_pallet_01`, `rebar_grid_01`, and `ConstructionWorld.performTelehandlerInteract()`.
- **Strict vehicle separation**: `_getVehicleTypeForMissionNumber(5)` maps strictly to `VehicleType.telehandler`. `syncVehicleForActiveMission()` prevents Operator Mode from switching away from Telehandler on Level 5 (`only Level 4 allows Excavator <-> Dump Truck`), and `VehicleManager._updateVisibilities()` sets `telehandler.isVisible = (_activeVehicleType == VehicleType.telehandler)` (`renderTree()` skips hidden vehicles). Thus **Telehandler does NOT render in Levels 1–4 or 6–8, and Level 5 does not mix Dump Truck or Excavator**.
- **Existing tests**: Both `test/level5_telehandler_test.dart` (`6` tests) and `test/stage17_2_telehandler_integration_test.dart` (plus campaign E2E tests) already cover Telehandler kinematics, objective completion, and vehicle separation.

---

## 8. Exact Next Action

**Await user approval** of this audit and confirm the sprite-sourcing plan before editing any asset or Flutter code:
1. Either provide/generate a right-facing 2D orthographic Telehandler master artwork + modular part cutouts in `construction_asset_processor` (`Chassis/Body`, `Cabin`, `Orthographic Boom Base`, `Orthographic Inner Boom + Head`, `Orthographic Fork Carriage + Tines`, `Boom Lift Cylinder`, `Orthographic Outrigger`, and optionally high-res `Wheel`) so they can be processed cleanly into `replacement_parts/`, **or** authorize generating the orthographic Telehandler master and extracting its modular components in the asset processor next.
2. Once those clean orthographic sprites are approved in preview & audit, integrate them into Flutter Level 5 following the Dump Truck Phase 12 modular architecture.
