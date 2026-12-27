# STAGE 18.0 — COMPLETE PROJECT AUDIT & 30-LEVEL CAMPAIGN DESIGN PLAN

**Date:** 2026-12-27  
**Flutter Project (Audited Read-Only):** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Asset Processor (Read-Only):** `C:\Users\sk\Desktop\construction_asset_processor`  
**Target Device:** RMX5110 | Android 16 / API 36 | Landscape `2392 × 1080` | `480 dpi`  
**Baseline Static Analysis:** `flutter analyze` → `0 errors`, `2` pre-existing `unused_local_variable 'gesture'` warnings (`test/stage15_2_digging_deformation_test.dart:460`, `test/stage15_3_soil_collection_test.dart:703`).  
**Stage Rule Compliance:** **Zero code, asset, test, or `pubspec.yaml` changes were made during Stage 18.0.**

---

## 1. Current Project Architecture Audit

- **Tech Stack Verified (`pubspec.yaml`):**
  - Dart SDK `^3.10.4`, `flutter`, `flame: ^1.35.1`, `path_provider: ^2.1.5`, `flutter_lints: ^6.0.0`.
  - **Architectural Note:** `provider` is **not** in `pubspec.yaml`; state reactivity is currently implemented with `ValueNotifier` + `ValueListenableBuilder` (`configNotifier`, `fpsNotifier`, `telemetryNotifier`, `missionManager.uiNotifier`, `campaignManager.uiNotifier`, `vehicleManager.activeVehicleNotifier`).
- **Folder Structure Status:**
  - `lib/features/{home,gameplay,settings}/` contain only `.gitkeep` placeholders — **no structured app shell or screens exist**.
  - `lib/main.dart` boots `MaterialApp` directly into `Scaffold -> GameWidget<ConstructionGame>` with overlays `operator_controls`, `mission_hud`, and `mission_briefing` enabled at launch.
- **Persistence Backends:**
  - 5 separate local file archives: Terrain (`TerrainRegionArchiveBackend`), Soil (`SoilStateArchiveBackend`), World position (`WorldStateArchiveBackend`), Mission (`MissionArchiveBackend`), and Campaign (`CampaignArchiveBackend`).
  - **Missing Persistence:** No persistent settings archive (`Audio`, `Graphics`, `Controls`, `Gameplay`) and no persistent vehicle registry / ownership / unlock / upgrade / per-vehicle location archive.

---

## 2. Existing Vehicle Inventory & Implementation Status

### 2.1 Playable Fleet Components in `lib/game/components/vehicles/` and `excavator/`

| Vehicle ID / Type | Runtime Component | Artwork Package & Count | Mechanics & Animations | Device Status on RMX5110 | Audit Verdict & Gaps |
|---|---|---|---|---|---|
| `excavator` | `ExcavatorComponent` (`excavator_component.dart`) | 8 Stage 13.3 PNGs (`assets/images/excavator/components/`) + fallback illustration + attachment icons | Undercarriage translation, damped chassis pitch/sink suspension on grade, cabin slew/shake, boom/stick/bucket FK + 3 hydraulic cylinders, digging, dumping, attachment swap (`bucket`, `hydraulicBreaker`, `grapple`), soil conservation | Verified across Stages 14–17.7 (per repo reports) | **PRODUCTION READY** (Note: `undercarriage` is a single static track image without belt scroll animation; attachments `bucket`/`breaker`/`grapple` work via `AttachmentSelectionDialog`). |
| `dumpTruck` | `DumpTruckComponent` (`dump_truck_component.dart`) | 13 active sprites (`body/`, `wheels/`, `attachments/`, `details/`) + **569 total PNGs** in folder | Forward/reverse/brake locomotion, 3-wheel rotation (`front`, `rear_front`, `rear_back`), rear-hinged dump bed (`0..0.75 rad`), hydraulic hoist cylinder/piston, gravity tailgate, soil loading from Excavator & unloading deposits, bed-raised drive interlock (`>0.30 rad`) | Verified in Stage 17.1B/C & Phase 12 (per repo reports) | **PRODUCTION READY** (Heavy legacy cutout bloat on disk in `assets/images/vehicles/dump_truck/components/`). |
| `telehandler` | `TelehandlerComponent` (`telehandler_component.dart`) | 19 modular PNGs (`body/`, `cabin/`, `wheels/`, `mudguards/`, `boom/`, `hydraulics/`, `attachments/`, `details/`) + **762 total PNGs** in folder | 4WD locomotion + brake, wheel rotation, telescopic boom pitch (`-0.04..0.85 rad`), inner boom coaxial extension (`0..1.0`), 2-pin lift hydraulics, fork tilt (`-0.35..+0.35 rad`), stabilizer outriggers with drive interlock, pallet/rebar pickup & placement | Verified in Stage 17.2 (per repo reports) | **PRODUCTION READY** (Legacy cutouts remain on disk; `ConstructionWorld.performTelehandlerInteract` hardcodes `m5_obj_*` IDs and `brick_pallet_01` / `rebar_grid_01`). |
| `backhoeLoader` | `BackhoeLoaderComponent` (`backhoe_loader_component.dart`) | 29 Phase 14.2 PNGs in Flutter (`519` total PNGs on disk) **+ newer un-transferred `backhoe_loader_v2` in processor (`PHASE_14_3_1`)** | Front loader arm/bucket + rear excavator boom/dipper/bucket + 6 hydraulic cylinder pairs + vertical stabilizers (drive locked `>0.5`), dual soil capacities (`4000` front, `3500` rear) | **NOT PHYSICALLY VERIFIED** (`PHASE_14_2_13`: ADB was `OFFLINE`; user previously skipped Backhoe Loader) | **GATED / NEEDS REMEDIATION**: (1) Never device-verified; (2) `operator_controls_overlay.dart` omits **BRAKE** button; (3) `bh_btn_stab` has sticky latch bug (`deployStabilizers`/`retractStabilizers` stay `true` forever after press); (4) Missing from `ConstructionGame.onLoad()` exclusions & `ensureVehicleAssetsReady()`; (5) `MissionBriefingOverlay` & `MissionCardWidget` have `missionNumber != 6` hacks; (6) `backhoe_loader_v2` side-view correction exists only in processor. |
| `heavyHaul` | `HeavyHaulComponent` (`heavy_haul_component.dart`) | `heavy_haul_lowboy/` (`33 PNGs`) + legacy `lowboy_trailer/` (`1,237 PNGs`!) | Tractor + articulated Lowboy trailer fifth-wheel hitch (`±0.45 rad`), 3+3 wheel rotation, dual hydraulic ramps + ramp cylinder/piston, cargo selector (`compactExcavator`, `steelBeams`, `concretePipe`), tie-down interlock (`isTransportMovementAllowed`) | Verified in Phase 15.3.2 on RMX5110 (per report) | **PRODUCTION READY** (Not in `ensureVehicleAssetsReady()` / exclusion list; `ConstructionWorld.performHeavyHaulLoadEquipment/UnloadEquipment` hardcodes `m7_obj_*` IDs and `heavy_excavator_cargo`). |
| `mobileCrane` | `MobileCraneComponent` (`mobile_crane_component.dart`) | Active runtime `useV611Runtime = true` → `mobile_crane_v6_1_4` (`45 PNGs`); also `v6_1_1..v6_1_3`, `v5` (`38 PNGs`), legacy (`534 PNGs`) | 5-axle carrier drive/brake, outriggers with drive interlock, upper superstructure slew (`±1.2 rad`), telescopic 3-stage boom + luffing cylinder visible behind split cab glass, rotating pulleys, continuous wire rope + hook winch (`30..160 px`), load attach/release | Verified in Phase 16.6.3.6 (V6.1.5 on RMX5110) | **PRODUCTION READY** (`ConstructionWorld.performMobileCraneHookAction` hardcodes `m8_obj_*` IDs and `steel_beam_01`; `MobileCraneComponent` also has legacy V5 path preserved). |
| `cementMixer` | **Two implementations exist:** `CementMixerComponent` (V1.2, 39 PNGs, wired into `ConstructionWorld`) & `CementMixerV2Component` (V2, 26 PNGs incl. 12-frame brushed-silver drum, **unwired in `ConstructionWorld`**) | `cement_mixer_truck_v1_2/` (`39 PNGs`) + `cement_mixer_truck_v2/` (`26 PNGs`) + processor `cement_mixer_truck_v2_1/` (`29 PNGs`) | V1.2 verified on RMX5110 (`PHASE_17_10`, `PHASE_17_16`): 4-wheel drive/brake, 5 drum states (`stopped`, `slow`, `mixing`, `fast`, `reverseUnloading`), counter-rotating support rollers, chute deployment + hydraulics, concrete unloading. V2 (`CementMixerV2Component`): 12-frame silver drum sheet + 3 wheels + articulated chute, tested headlessly only. | **V1.2 verified on RMX5110 (`PHASE_17_16`); V2 headless only** | **NEEDS CAMPAIGN WIRING & DECISION**: Neither V1.2 nor V2 is assigned to any campaign mission (`_getVehicleTypeForMissionNumber` omits `cementMixer`). `SoilStateSnapshot` / `_restoreSavedVehicleStates` / `_handleMissionWorldActivated` omit `cementMixer`. Concrete pour visual & pour-zone objective logic not yet built. |

---

## 3. Existing Campaign Inventory (`8` Active Levels + `2` Unreferenced Legacy Templates)

Currently defined in `MissionRegistry.eightLevelCampaignMissions()` (`lib/game/missions/mission_registry.dart:24-33`):

| Level | `missionId` | Assigned Vehicle | Environment Profile | Primary Mechanics & Objectives | Reward | Status |
|---|---|---|---|---|---|---|
| **1** | `foundation_excavation_01` | `excavator` | `foundationSite` | Single excavation objective: 70 px depth, `7000` vol dig & dispose (`280..980` → `1180..1680`) | `500` | **Approved / Working** |
| **2** | `roadside_trench_02` | `excavator` | `roadside` | Single excavation objective: 55 px depth, `10000` vol trench dig & dispose (`1900..3100` → `3200..3600`) | `750` | **Approved / Working** |
| **3** | `construction_clearance_03` | `excavator` | `clearanceSite` | Single excavation objective: 75 px depth, `15000` vol clearance dig & dispose (`3700..4900` → `5100..5650`) | `1200` | **Approved / Working** |
| **4** | `dump_truck_site_04` | `dumpTruck` (+ `excavator` loader) | `roadside` | 4 sequential objectives: drive to pit (`1000..1600`), receive `5000` soil (`excavator -> dumpTruck`), haul (`3600..4200`), tip bed & dump `5000` soil | `2000` | **Working mechanistically, broken vehicle visibility (see §4)** |
| **5** | `telehandler_site_05` | `telehandler` | `clearanceSite` | 8 sequential objectives: drive fwd/rev, boom pitch/ext, align & pick `brick_pallet_01`, transport, elevated scaffold place, pick/place `rebar_grid_01`, stow outriggers & park | `2500` | **Approved / Working** |
| **6** | `backhoe_site_06` | `backhoeLoader` | `foundationSite` | 4 sequential objectives: deploy stabilizers, rear boom excavate `60 px / 3000 vol`, front loader scoop, front dump at disposal | `3000` | **GATED (Backhoe skipped / unverified on device; UI & input bugs)** |
| **7** | `heavy_haul_site_07` | `heavyHaul` | `roadside` | 5 sequential objectives: drive to depot, lower ramps & load `heavy_excavator_cargo`, engage straps, haul (`3000..5500`), lower ramps & unload | `3500` | **Approved / Working** |
| **8** | `mobile_crane_site_08` | `mobileCrane` | `clearanceSite` | 6 sequential objectives: drive to site, deploy outriggers, slew & lower hook, attach `steel_beam_01`, lift & transport, place in erection slot | `4000` | **Approved / Working** |
| *Legacy* | `multi_objective_site_04` & `multi_step_site_05` (`mission_config.dart:143, 232`) | *(Unassigned)* | `clearanceSite` | Defined as factory methods on `MissionConfig` (`breaker` wall, `rubble`, `pipe`, `roadbedPrep`, `rebar`), **NOT** included in `eightLevelCampaignMissions()` | `1500` / `2000` | **Orphaned templates** (Capabilities already exist in `ExcavationMission` & `AttachmentInteractionController`!) |

---

## 4. Vehicle Management & Switching Defect — Root Cause Diagnosis

**Observed Symptom Reported by User:**
> *"Two vehicles are not appearing correctly in their expected locations, and when a specific vehicle is selected or switched to, another vehicle disappears."*

### Verified Root Causes in Source Code

1. **Aggressive Mutual Hiding in `VehicleManager._updateVisibilities()` (`lib/game/components/vehicles/vehicle_manager.dart:109-118`):**
   - `selectVehicle(type)` unconditionally sets `isVisible = (_activeVehicleType == <vehicle>)` for all 7 vehicles.
   - **Direct failure in Level 4 (`dump_truck_site_04`):** Level 4 requires **both** the `Excavator` (parked at `X = 950.0` to dig/load) and the `DumpTruck` (`X = 0 -> 1000..1600 -> 3600..4200`). When `DumpTruck` is active at spawn, `excavator.isVisible = false` makes the Excavator vanish; when switching to `Excavator` to dig soil, `dumpTruck.isVisible = false` makes the Dump Truck disappear from the loading zone!
2. **Scene Cleanup Unmounting Persistent Vehicles in `ConstructionWorld._syncVehicleMountingFor()` (`lib/game/world/construction_world.dart:1326-1350`):**
   - Selecting `VehicleType.mobileCrane` iterates all 7 vehicles and calls `v.removeFromParent()` on the other 6, tearing them completely out of the Flame component tree (`parent == null`) rather than cleanly managing active/static presence per mission config.
3. **Single Shared Spawn Coordinate & Incomplete Position Persistence (`construction_world.dart:1012-1020`, `1094-1158`, `2411-2486`):**
   - `ConstructionWorld.onLoad()` constructs all 7 vehicles at the **exact same `initialX`** (`restoredWorld.excavatorWorldX ?? GameConstants.defaultExcavatorX`).
   - `buildWorldStateSnapshot()` stores only a single `excavatorWorldX = activeComp.position.x`.
   - `SoilStateSnapshot.vehicleStates` only persists `excavator_x` and `dump_truck_x` — **zero saved X positions** for `telehandler`, `backhoeLoader`, `heavyHaul`, `mobileCrane`, or `cementMixer`.
   - `onLoad()` then forces `vehicleManager.selectVehicle(activeTargetVehicle, worldX: initialX, groundY: initialSupportY)`, placing any newly switched or cold-started mission vehicle at the previous mission's last coordinate instead of its mission-designated spawn X (and `MissionConfig` lacks per-level vehicle spawn offsets or support-vehicle spawn coordinates).
4. **Hardcoded `missionNumber` → `VehicleType` Switch (`construction_world.dart:1164-1179`) & No `VehicleRegistry`:**
   - `_getVehicleTypeForMissionNumber(int number)` hardcodes cases `4, 5, 6, 7, 8` and defaults everything else to `VehicleType.excavator`. `MissionConfig` does **not** declare its designated `VehicleType` or allowed co-present helper vehicles.
   - No `VehicleRegistry` exists; there is no separation between: (a) owned/unlocked garage roster, (b) garage preview selection, (c) mission's mandatory playable vehicle, (d) mission's static/helper props, and (e) active gameplay controller instance.
5. **Conflation with Debug Toggle & `applyConfig()` Overwrites (`construction_game.dart:394-401`, `construction_world.dart:1214-1236`, `2214-2276`):**
   - `updateConfig()` invokes `world.syncVehicleForActiveMission()` whenever `!developerDebugMode` AND rebuilds `excavator` inside `applyConfig()`. If Dev Debug mode is exited, it silently overrides the selected vehicle; if a mission is switched via `_handleMissionWorldActivated()` (`construction_world.dart:2505-2561`), inactive vehicle coordinates are not properly reset (`excavator` keeps stale X except Level 4; `cementMixer` is never reset).
6. **Inconsistent Deferred Preload & Async Self-Loading Races (`construction_game.dart:322-375`, `construction_world.dart:1245-1305`):**
   - `ensureVehicleAssetsReady()` handles only `dumpTruck`, `telehandler`, `mobileCrane`, and `cementMixer` — **missing `backhoeLoader` and `heavyHaul`**.
   - `ConstructionGame.onLoad()` excludes `dumpTruck`, `telehandler`, `cementMixerV12`, `mobileCrane*` — **missing `backhoeAssetIds` and `cementMixerV2AssetIds`**.
   - `DumpTruckComponent` and `TelehandlerComponent` also start uncoordinated `_loadComponentSprites()` calls inside `render()`/`update()`.
7. **`groundY` Hardcoded Override Fighting Dynamic Terrain (`dump_truck_component.dart:448`, `heavy_haul_component.dart:321`, `backhoe_loader_component.dart:307`, `mobile_crane_component.dart:406`, `cement_mixer_component.dart:164`):**
   - Each vehicle component assigns `position.y = groundY` (`120.0` default) inside `update(dt)`, while `ConstructionWorld.update()` overrides `activeComp.position.y = terrain.getTrackSupportHeightAt(x)`. Any vehicle on deformed terrain or grade oscillates between `groundY` and `activeTerrainY`.

### Required Corrections (Stage 18.1 Scope) & Risks to Existing Campaign Progress
- **Corrections:** Introduce immutable `VehicleDefinition` + `VehicleRegistry` + `GarageState` (completely decoupled from `CampaignManager` and level `assignedVehicle`); store per-vehicle world state keyed by stable vehicle ID; replace blind `_updateVisibilities()` + `_syncVehicleMountingFor()` with declarative `MissionVehicleSetup` (primary playable vehicle + optional explicitly declared companion/static vehicles like Level 4's loader Excavator + clean unmounting of uninvolved vehicles); wire `ensureVehicleAssetsReady()` uniformly for all 7 vehicles; remove `position.y = groundY` fights in favor of terrain support height provider.
- **Risks to Existing Campaign Progress:** Existing `campaign_archive.json`, `mission_archive.json`, `soil_state_archive.json`, and `world_state_archive.json` must remain backward-compatible so existing player coins (`PlayerWallet`), mission unlocks, and Levels 1–8 completion records migrate seamlessly without wiping saves or duplicating rewards.

---

## 5. Existing Environment Audit

- **Accepted Sparse Design (`PHASE_17_6`, `PHASE_17_7`, `PHASE_17_7_1`):**
  - **Environment V2.1 (`environment_v2_1_catalog.dart`):** 162 transferred PNGs across `backgrounds(7)`, `ground(23)`, `soil(16)`, `rocks(24)`, `construction_materials(28)`, `vegetation(51)`, `other_materials(13)` (`Granite terrain texture.png` properly excluded).
  - **7-Layer Parallax (`environment_parallax_controller.dart`, `construction_backdrop.dart`):** Layers A–G (`3840×1080`, `horizonFractionY = 892/1080`, `0.05..0.94` speeds), masked sparse clouds on `layer_a`, 1 crane landmark per 2 tiles on `layer_d`, softened alpha on `layer_e`/`layer_f`.
  - **Deformable Terrain (`terrain_component.dart`, `terrain_segment.dart`, `terrain_surface_profile.dart`):** 3 profiles (`foundation`, `roadsideAsphalt`, `clearanceMixed`) using uniform-scale `ImageShader(TileMode.repeated, TileMode.clamp)`.
- **Verified Defect / Conflict in Prop Layer (`ConstructionObjectComponent` vs `EnvironmentDecorationComponent`):**
  - `ConstructionWorld` mounts **two separate scenery renderers** simultaneously:
    1. `EnvironmentDecorationComponent` (`envSiteProps`, priority `3`) using real Environment V2.1 artwork (`EnvironmentV21Catalog.worldObjects`), respecting `EnvironmentDensityConfig` (`moderate` by default, `sparse` available).
    2. `ConstructionObjectComponent` (`constructionObjects`, priority `5`, `construction_object_layout.dart`) drawing **procedural flat-colored vector rectangles/cones/staticMachinery per 800px cell WITHOUT respecting `EnvironmentDensityConfig.sparse`** and containing up to 11 objects/cell in `foundationSite`!
  - Also, `assets/images/environment/` still contains 3 legacy root PNGs (`construction_site_panoramic_background_15.png`, `Gemini_Generated_Image_3s83433s83433s83.png`, `Gemini_Generated_Image_cm9zpfcm9zpfcm9z.png`) and `EnvironmentDecorationLayout` defaults to `moderate` instead of `sparse`!
  - **Plan:** Switch campaign default density to `EnvironmentDensityConfig.sparse`, restrict per-level props by job type (`EnvironmentJobTheme`), remove/tame procedural `ConstructionObjectComponent` decorative clutter (`staticMachinery`, random cones/rubble overlap), and inspect all V2.1 objects at gameplay scale in Stage 18.8.

---

## 6. UI Screen Inventory Audit

| Screen / Overlay | Current Implementation | Missing / Defects at `2392×1080` Landscape |
|---|---|---|
| **Home / Start Screen** | **MISSING** (`lib/features/home/.gitkeep` only) | App boots directly into `GameWidget` Level 1 with briefing popup over gameplay. No branding, no Start Campaign / Continue / Garage / Levels / Settings, no progress overview. |
| **Level Selection Screen** | `MissionSelectionOverlayWidget` (`mission_selection_overlay.dart`) | In-game modal card strip (`maxW = 790`, horizontal `Row` of cards). Will break/become tiny on 30 levels. Shows no vehicle icon/badge per level, no difficulty rating, no location/job category filter, no environment preview. Contains `missionNumber != 6` hack in `MissionCardWidget`. |
| **Garage / Vehicle Selection** | **MISSING** | Only a small top-bar pill (`op_btn_vehicle_switch`) that cycles vehicles in Dev Debug mode or swaps Excavator/DumpTruck in Level 4. No vehicle gallery, specs, upgrade state, campaign assignments, or non-destructive garage selection. |
| **Settings Screen** | Tiny pause `AlertDialog` (`SIMULATOR SETTINGS` in `operator_controls_overlay.dart:245-330`) | Shows only telemetry text (`World X`, `Bucket`, `Piles`) + `RESET WORLD` + `RESUME`. **Zero Audio, Graphics, Controls, or Gameplay settings.** (`GameConfig.soundEnabled = false` is unexposed dead flag). |
| **Pause Screen** | Merged into `SIMULATOR SETTINGS` dialog (`op_btn_pause_menu`) | No Resume / Restart Level / Level Select / Settings / Return to Home Menu buttons. |
| **Loading Screen** | **MISSING** | Black/sky blank frame while `GameAssetRepository.preloadAssets` decodes PNGs synchronously in `onLoad()`. |
| **Gameplay HUD** | `MissionHudOverlayWidget` (`mission_hud_overlay.dart`, `width: 242`) + `OperatorControlsOverlayWidget` (`1,991 lines`!) | Top bar pills (`MENU`, `RESET`, `CAM FOLLOW`, `VEHICLE`, `EQUIP`, `INTERACT`, `OPERATOR/DEV`), monospace styling, `_VehicleTelemetryHudStrip` hardcodes `switch (missionNumber) { 4, 5, 6, 7, 8 }`. Backhoe pad missing `BRAKE` and has sticky `STAB` bug. `Operator/Dev Debug` button exposed directly to players in Operator Mode. |
| **Mission Briefing & Completion** | `MissionBriefingOverlayWidget` & `MissionCompletedOverlayWidget` | Briefing hardcodes `missionNumber != 6`; Completion hardcodes `Excavator`/`Depth/Soil` fallback vs `take(4)` objectives; lacks Retry / Next Level direct transition button (`CONTINUE` just dismisses modal!) and Coin reward animation / Next Level unlock flow. |
| **Game Over / Failure / Upgrades** | **MISSING** | No explicit mission fail/safety violation state (e.g., overload/tipping or out-of-bounds warning retry) and no Garage upgrades UI. |

---

## 7. Complete 30-Level Campaign Design Matrix

### Campaign Design Principles
- **30 Total Playable Levels:** Preserves existing Levels **1–5, 7, 8** cleanly; preserves Level **6 (`backhoe_site_06`)** slot with an explicit readiness gate (see Section 8 & Backhoe decision below); adds **22 genuinely distinct new missions (Levels 9–30)**.
- **Strict Vehicle Rule:** Every level designates **one primary playable vehicle** (`assignedVehicle`) matching its real mechanical systems. Only Level 4 explicitly includes an optional companion Excavator at the loading pit (rendered cleanly, never disappearing). All other levels spawn **only** their assigned vehicle.
- **No Unfinished Vehicle Silent Reuse:** Levels 9–30 assign only verified mechanical systems (`excavator` including bucket/breaker/grapple attachments, `dumpTruck`, `telehandler`, `heavyHaul`, `mobileCrane`, and `cementMixer` using V2 silver-drum mechanics once integrated with concrete-pour missions). No additional `backhoeLoader` levels are added in Levels 9–30 unless the user explicitly approves Backhoe Loader remediation & device verification in a dedicated gate.

### 30-Level Assignment Matrix

| Lvl | `missionId` | Title | Location | Construction Job | Assigned Vehicle | Required Equipment / Mechanics | Environment Profile | Reward | Diff. | Prereq |
|---:|---|---|---|---|---|---|---|---|---|---|
| **1** | `foundation_excavation_01` | Foundation Excavation | North Lot A | Bulk pit dig & soil disposal (`70px / 7000 vol`) | `excavator` | Standard bucket, boom/stick/bucket, dig & dump | `foundationSite` | 500 | Easy | Unlocked |
| **2** | `roadside_trench_02` | Roadside Utility Trench | West Corridor | Long utility trench dig & haul (`55px / 10000 vol`) | `excavator` | Standard bucket, track travel, precision trenching | `roadside` | 750 | Easy | Lvl 1 |
| **3** | `construction_clearance_03` | Construction Site Clearance | South Demolition Pad | Deep clearing excavation (`75px / 15000 vol`) | `excavator` | Standard bucket, multi-pass deep excavation | `clearanceSite` | 1200 | Medium | Lvl 2 |
| **4** | `dump_truck_site_04` | Earthworks Soil Hauling | West Highway Fill | Load soil at pit, haul & tip dump (`5000 vol`) | `dumpTruck` (+ companion `excavator`) | Hydraulic dump bed, tailgate, pit alignment & unload | `roadside` | 2000 | Medium | Lvl 3 |
| **5** | `telehandler_site_05` | High-Reach Pallet & Rebar Placement | Structural Yard B | Pick brick pallet & rebar, stabilize outriggers, elevated placement | `telehandler` | Telescopic boom, inner extension, fork tilt, outriggers | `clearanceSite` | 2500 | Medium | Lvl 4 |
| **6** | `backhoe_site_06` | Backhoe Trench & Front Scoop *(Gated)* | Utility Annex C | Deploy stabilizers, rear dig (`60px / 3000 vol`), front scoop & dump | `backhoeLoader` *(Pending Gate)* | Rear boom/dipper/bucket, front loader, stabilizers | `foundationSite` | 3000 | Medium | Lvl 5 |
| **7** | `heavy_haul_site_07` | Lowboy Heavy Equipment Mobilization | Industrial Depot → Sector 4 | Deploy ramps, load compact excavator, strap lock, haul & unload | `heavyHaul` | Fifth-wheel articulation, ramps, tie-down interlocks | `roadside` | 3500 | Medium | Lvl 6* |
| **8** | `mobile_crane_site_08` | Structural Steel Beam Erection | High-Bay Steel Frame | Position crane, outriggers, slew, lower winch & place steel beam | `mobileCrane` | Outriggers, slew, telescopic boom, cable winch & hook | `clearanceSite` | 4000 | Hard | Lvl 7 |
| **9** | `foundation_footing_concrete_09` | Concrete Footing Pour | North Lot Foundation | Mix fresh concrete, drive to footing form, deploy chute & pour | `cementMixer` | Drum `mixing`/`fast`, zone alignment, `reverseUnloading` chute pour | `foundationSite` | 2200 | Easy | Lvl 8 |
| **10** | `breaker_demolition_10` | Reinforced Slab Demolition | Old Warehouse Pad | Equip hydraulic breaker, shatter 3 concrete slabs & clear access | `excavator` | Attachment switch → `hydraulicBreaker`, camera impact shatter | `clearanceSite` | 2400 | Medium | Lvl 9 |
| **11** | `quarry_aggregate_haul_11` | Crushed Stone Roadbed Delivery | Quarry Stockpile → Roadbed | Load gravel batches at hopper, haul across corridor & spread/tip at 2 pads | `dumpTruck` | Multi-stop haulage, brake control, controlled bed tipping | `clearanceSite` | 2600 | Medium | Lvl 10 |
| **12** | `grapple_pipe_trench_12` | Storm Drain Pipe Laying | East Drainage Cut | Equip grapple, pick 3 concrete pipes from staging & seat in open trench | `excavator` | Attachment switch → `grapple`, grab/transport/release in target zone | `roadside` | 2800 | Medium | Lvl 11 |
| **13** | `curb_sidewalk_pour_13` | Roadside Curb & Gutter Concrete | Perimeter Avenue | Agitate mix at slow/mixing speed, deliver split concrete pours to 2 curb bays | `cementMixer` | Multi-zone precision parking & timed concrete discharge | `roadside` | 2900 | Medium | Lvl 12 |
| **14** | `brick_masonry_supply_14` | Multi-Tier Masonry Pallet Supply | Block B Scaffolding | Transport 2 timber & brick pallets at varied boom heights & fork tilts | `telehandler` | Outrigger deploy at upper lift, fork leveling, dual placement | `foundationSite` | 3000 | Medium | Lvl 13 |
| **15** | `steel_girder_lowboy_15` | Structural Steel Girder Freight | Steelworks → Crane Yard | Load steel beams on lowboy, secure tie-downs, haul long route & unload | `heavyHaul` | Cargo select `steelBeams`, ramp & strap safety interlock | `roadside` | 3200 | Medium | Lvl 14 |
| **16** | `bridge_abutment_crane_16` | Twin Abutment Girder Lift | Overpass Construction | Stabilize crane, lift 2 sequential beams cleanly over work zone into piers | `mobileCrane` | Outriggers, dual pick/transport/place, boom extension & winch | `roadside` | 3400 | Hard | Lvl 15 |
| **17** | `roadbed_grading_excavation_17` | Subgrade Cut & Compaction Prep | Ring Road Section 3 | Cut high-spot soil berm (`65px`), dump at embankment & grade roadbed | `excavator` | Standard bucket dig + `roadbedPreparation` pass | `roadside` | 3500 | Medium | Lvl 16 |
| **18** | `spoil_evacuation_convoy_18` | Heavy Tunnel Spoil Evacuation | West Cut Embankment | Transport 2 full `8000` soil loads from staging loader to distant landfill pad | `dumpTruck` | High-volume multi-cycle haulage, pit tipping accuracy | `foundationSite` | 3600 | Medium | Lvl 17 |
| **19** | `foundation_slab_continuous_pour_19` | Commercial Slab Continuous Pour | Tower Podium Pit | High-speed mixing transit followed by uninterrupted chute pour to fill slab (`100%`) | `cementMixer` | `fast` agitation, exact chute reach over slab form, full pour | `foundationSite` | 3800 | Medium | Lvl 18 |
| **20** | `culvert_pipe_heavy_haul_20` | Precast Culvert Pipe Transport | Pipe Yard → Highway Culvert | Load `concretePipe` cargo on Lowboy, execute tight reverse/steer alignment & unload | `heavyHaul` | Cargo select `concretePipe`, fifth-wheel articulation, ramps & straps | `clearanceSite` | 4000 | Hard | Lvl 19 |
| **21** | `steel_rack_telehandler_21` | Rooftop Steel Frame Feeding | Industrial Bay 2 | Deploy front outriggers, extend boom past 75% stroke to feed upper truss racks | `telehandler` | Deep telescopic extension, load-moment safety with outriggers | `clearanceSite` | 4200 | Hard | Lvl 20 |
| **22** | `demolition_sort_excavator_22` | Demolition Break, Dig & Debris Sort | Brownfield Plant | Shatter 2 concrete walls (`breaker`), swap to `bucket` to dig sump (`70px`), swap to `grapple` to clear steel | `excavator` | Multi-attachment workflow (`hydraulicBreaker` → `bucket` → `grapple`) | `clearanceSite` | 4500 | Hard | Lvl 21 |
| **23** | `prefab_panel_crane_23` | Precast Concrete Wall Erection | Civic Building Site | Position crane between staging pads, extend boom high, slew carefully & seat 2 heavy panels | `mobileCrane` | Long-boom lift, load-moment stability (`isStabilityWarningActive == false`) | `foundationSite` | 4600 | Hard | Lvl 22 |
| **24** | `asphalt_subbase_dump_24` | Asphalt Millings & Subbase Haul | Highway Repaving Zone | Deliver 2 separate material grades from depot hoppers across long roadwork zone | `dumpTruck` | Long-distance driving + 2 exact drop zone discharges | `roadside` | 4700 | Medium | Lvl 23 |
| **25** | `bridge_pier_concrete_25` | Bridge Pier High-Volume Pour | Viaduct Pier Row | Maintain continuous drum rotation during transit and execute precision pour into 3 pier bases | `cementMixer` | Multi-bay concrete metering without wasting charge | `roadside` | 4900 | Hard | Lvl 24 |
| **26** | `rebar_and_timber_logistics_26` | Dual-Zone Framing & Rebar Logistics | Multi-Building Lot | Collect timber bundle & rebar cages from separated yards and place onto elevated deck slots | `telehandler` | Multi-leg pick & high-elevation precision placement | `foundationSite` | 5100 | Hard | Lvl 25 |
| **27** | `fleet_machinery_relocation_27` | Heavy Fleet Machinery Relocation | South Clearance → North Lot | Pick up compact excavator cargo (`compactExcavator`), navigate debris zone & deliver to North Lot | `heavyHaul` | Strict safety interlock, multi-zone long haul, clean ramp unload | `clearanceSite` | 5300 | Hard | Lvl 26 |
| **28** | `deep_sewer_shaft_excavation_28` | Deep Sewer Shaft Excavation | Central Utility Shaft | Excavate deep precision shaft (`80px / 18000 vol`) and bank spoil cleanly inside narrow disposal berm | `excavator` | Precision deep reach (`max 80.7px`), strict zero-spill disposal | `foundationSite` | 5600 | Hard | Lvl 27 |
| **29** | `tower_truss_crane_operation_29` | High-Reach Roof Truss Rigging | Terminal Canopy | Slew and hoist 2 structural trusses at maximum boom elevation and lower gently onto canopy columns | `mobileCrane` | Outriggers mandatory, max boom extension, gentle hook placement | `clearanceSite` | 6000 | Expert | Lvl 28 |
| **30** | `grand_terminal_completion_30` | Grand Terminal Structural Capstone | Main Construction Terminal | Final capstone: heavy crane erection of main terminal ridge girders + precision placement under strict stability limits | `mobileCrane` | Full mastery: positioning, outriggers, slew, extend, winch control | `foundationSite` | 7500 | Expert | Lvl 29 |

> **Mission Structure Standard (Every Level 1–30):** Intro Briefing → Designated Spawn & Camera Framing → Ordered Dependency Objectives (`ConstructionObjectiveDefinition`) → Live Vehicle-Specific HUD & Adaptive Controls → Zone/Prop Storytelling (sparse & clear) → Real Mechanical Interaction → Completion Validation → Non-Duplicate Coin Reward (`PlayerWallet`) + Next-Level Unlock + Archive Flush.

---

## 8. Asset Gaps & Cleanup Requirements

1. **Concrete Pour & Target Visual Props (New Gameplay Need for Levels 9, 13, 19, 25):**
   - `CementMixer` (`V1.2` or `V2`) currently lacks a rendered concrete footing/curb/slab formwork target visual and pour-stream/fill effect synchronized with `totalDeliveredVolume`.
2. **Cement Mixer V2 Decision:**
   - Processor `cement_mixer_truck_v2` (`26 PNGs`) is already in `assets/images/vehicles/cement_mixer_truck_v2/`, and `cement_mixer_truck_v2_1` (`29 PNGs`) also exists in processor. Decide in Stage 18.1 whether Cement Mixer missions use V1.2 (device-verified on RMX5110) or wire V2 (silver 12-frame drum + device-verify on RMX5110).
3. **Interactive World Cargo Sprites (`MissionZonesComponent._renderMissionProps`):**
   - Currently renders cargo props (`brick_pallet_01`, `rebar_grid_01`, `steel_beam_01`, `heavy_excavator_cargo`, concrete slabs/pipes) as plain colored rounded rectangles (`drawRRect` with amber/blue/orange fill). Replacing these with clean V2.1 side-view sprite crops (`Steel beam pile.png`, `Rebar bundle.png`, `Brick pile.png`, `Pipe pile.png`, `Individual bricks.png`, etc.) will immediately eliminate placeholder geometry in missions.
4. **Home Screen, Level Map & Garage UI Art:**
   - Need clean, high-resolution non-collaged hero artwork / vehicle thumbnail badges rendered cleanly from the approved side-view vehicle masters (no melted AI collages; generate or compose from existing verified masters in `construction_asset_processor` if new UI illustrations are needed).
5. **Backhoe Loader Decision Gate (`Level 6` & `backhoe_loader_v2`):**
   - **Critical Question for Stage 18.1 / Backhoe Fix:** Flutter has Phase 14.2 `backhoe_loader` (untested on device, UI missing `BRAKE` + sticky `STAB` bug), while processor has newer `backhoe_loader_v2` (`PHASE_14_3_1`). We must **not** silently run untested Backhoe missions. Stage 18.1/18.2 will gate `backhoe_site_06` behind an explicit fix + visual inspection + RMX5110 check, or provide a clean unlock/skip policy as approved.
6. **Flutter Asset Directory Bloat (`assets/images/vehicles/`):**
   - ~3,600+ unused legacy cutout PNGs remain inside `backhoe_loader`, `dump_truck`, `telehandler`, `lowboy_trailer`, `mobile_crane`. Removing unused unreferenced cutouts (while keeping rollbacks in git / processor) will cut APK size (`~523 MB` currently) significantly before Stage 18.9 device testing.

---

## 9. Risk, Preservation & Phased Execution Plan

### Preservation Guarantees
- `C:\Users\sk\Desktop\ashrafprojects\construction_simulator` preserves git tag checkpoints (`pre-phase17-6-env-v2-1`, `pre-phase17-16-silver-drum-final-animation`, plus a new `pre-stage18-0-expansion` tag before Stage 18.1 code edits).
- Levels 1–5, 7, 8 core physics, terrain mass-conservation invariants, and existing `PlayerWallet` / `CampaignArchive` save compatibility remain preserved across schema upgrades.
- Asset processor outputs remain untouched until an explicit asset stage needs V2.1/Backhoe/Mixer exports.

### Phased Execution Order (Matches Section 19)
1. **Stage 18.0 (This Document):** Audit & 30-level design matrix. **COMPLETE (0 code changes).**
2. **Stage 18.1:** Vehicle Registry + Garage/Mission separation + Visibility/Spawning fix + Cement Mixer runtime unification + Backhoe input/preload fix + dedicated vehicle-system regression tests.
3. **Stage 18.2:** Data-driven `MissionConfig.assignedVehicle` + 30-level campaign architecture, unlock chain, migration & campaign tests.
4. **Stage 18.3:** Batch 1 of new levels (Levels 9–15: Concrete Pour, Breaker Demo, Quarry Haul, Grapple Pipe, Curb Pour, Masonry Telehandler, Steel Lowboy) + playability/visual verification.
5. **Stage 18.4:** Remaining new levels (Levels 16–30) + full mission playability & completion tests (0 placeholders).
6. **Stage 18.5:** Vehicle & gameplay animation polish (chassis suspension, smooth wheel/track kinematics, hydraulic damping, concrete pour visuals, Terrain V2.1 cargo sprites).
7. **Stage 18.6:** Redesigned Home Screen, 30-Level Grid/Map Selection Screen, and Garage & Vehicle Selection Screen + navigation tests.
8. **Stage 18.7:** Functional Persistent Settings Screen (Audio, Graphics/Density, Controls sensitivity/size, Camera/Assist) + Pause, Briefing, Completion, Loading, Dialogs & consistent design system.
9. **Stage 18.8:** Environment V2.1 & Artwork Quality Audit across all 30 levels at gameplay scale (`sparse` density default, eliminate `ConstructionObjectComponent` procedural clutter).
10. **Stage 18.9:** Full `flutter analyze`, sequential `flutter test -j 1`, readiness gate check, RMX5110 physical-device verification (`2392×1080`), and `CONSTRUCTION_SIMULATOR_30_LEVEL_EXPANSION_ACCEPTANCE_REPORT.md`.
