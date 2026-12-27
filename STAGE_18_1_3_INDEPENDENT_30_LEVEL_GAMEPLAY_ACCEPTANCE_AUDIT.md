# STAGE 18.1.3 — INDEPENDENT 30-LEVEL CAMPAIGN GAMEPLAY ACCEPTANCE AUDIT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Mode:** Strictly Read-Only Audit (no Dart, test, asset, `pubspec.yaml`, manifest, or campaign data modified; no physical-device testing)  
**Production Registry Count:** **30** (`MissionRegistry.thirtyLevelCampaignMissions()`, `CampaignConfig.thirtyLevels()`, `ConstructionWorld` default)

---

## 1. Category Verdicts

| Category | Verdict | Notes |
| :--- | :--- | :--- |
| 1. Production 30-Level Registry & UI Consistency | **PASS** | `MissionRegistry.thirtyLevelCampaignMissions()`, `CampaignConfig.thirtyLevels()`, `ConstructionWorld`, `CampaignManager`, and `MissionSelectionOverlayWidget` all expose the exact same 30 unique production missions. |
| 2. Levels 9–30 Individual Gameplay & Triggers | **PASS** | All 22 extended levels have distinct mission IDs, zones, volumes/targets, environments, and rewards, and map to implemented mechanics in `ConstructionWorld` and `AttachmentInteractionController`. |
| 3. Level 6 Reassignment (`utility_trench_site_06`) | **PASS** | Uses `VehicleType.excavator`; all 3 sequential objectives (`m6_obj_1_break`, `m6_obj_2_excavate` with `60px` depth + `3000` vol, `m6_obj_3_pipe`) execute via implemented Excavator breaker, terrain digging/disposal, and grapple mechanics. |
| 4. Accepted Levels 1–5 & 7–8 Regression | **PASS** | Original `missionId`s, rewards, objective sequences, and trigger windows (`missionNumber == 4, 5, 7, 8` guards in `ConstructionWorld`) remain intact and pass all E2E tests. |
| 5. Immediate Unlock & Selection (Levels 1–30) | **PASS** | Zero progression, star, wallet, or prior-completion locks; `CampaignProgress.cardStatusFor` unlocks every entry in the registry immediately. |
| 6. Paused Vehicles Protection (`backhoeLoader`, `cementMixer`) | **PASS** | Both have `isCampaignEnabled: false`, 0 campaign level assignments, startup preload exclusion in `ConstructionGame` (`lib/game/construction_game.dart:350-375`), and no fallback instantiation. |
| **OVERALL ACCEPTANCE** | **PASS** | All 30 production levels are genuine, distinct, immediately selectable, startable, and playable with active verified vehicles. |

---

## 2. Complete 30-Level Production Campaign Table

| # | Mission ID | Mission Name | Primary / Companion | Objectives (In Order) | Required Gameplay Interaction | Completion Condition | Reward | Selectable & Startable |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- | :-: | :-: |
| 1 | `foundation_excavation_01` | `MISSION 01 — FOUNDATION EXCAVATION` | `excavator` / — | `foundation_excavation_01_excavation_obj` | Drive to pit (`280..980`), dig soil to 70px, dump in `1180..1680` | Volume `>= 7000`, depth `>= 70px` | 500 | Yes |
| 2 | `roadside_trench_02` | `MISSION 02 — ROADSIDE TRENCH` | `excavator` / — | `roadside_trench_02_excavation_obj` | Dig trench (`1900..3100`) to 55px, dump in `3200..3600` | Volume `>= 10000`, depth `>= 55px` | 750 | Yes |
| 3 | `construction_clearance_03` | `MISSION 03 — CONSTRUCTION SITE CLEARANCE` | `excavator` / — | `construction_clearance_03_excavation_obj` | Dig site (`3700..4900`) to 75px, dump in `5100..5650` | Volume `>= 15000`, depth `>= 75px` | 1200 | Yes |
| 4 | `dump_truck_site_04` | `LEVEL 4 — DUMP TRUCK EARTHMOVING & MATERIAL HAULING` | `dumpTruck` / `excavator` | 1. `m4_obj_1_position_loading`<br>2. `m4_obj_2_receive_cargo`<br>3. `m4_obj_3_transport_cargo`<br>4. `m4_obj_4_unload_dump` | Drive truck to `1000..1600`; switch to Excavator to dig & load truck; drive to `3600..4200`; tip bed to unload | All 4 sequential objectives + `2500` vol loaded & `>= 1500` vol dumped | 2000 | Yes |
| 5 | `telehandler_site_05` | `LEVEL 5 — TELEHANDLER MATERIAL HANDLING & PLACEMENT` | `telehandler` / — | 1. `m5_obj_1_familiarization`<br>2. `m5_obj_2_boom_ops`<br>3. `m5_obj_3_fork_align`<br>4. `m5_obj_4_pickup_ground`<br>5. `m5_obj_5_transport_route`<br>6. `m5_obj_6_place_scaffold`<br>7. `m5_obj_7_precision_rebar`<br>8. `m5_obj_8_challenge_park` | Drive fwd/rev in `500..800`; pitch/extend boom; align & lift `brick_pallet_01` (`1000`); haul (`1400..1800`); elevate onto scaffold; place `rebar_grid_01` (`2600` -> `3100`); park & deploy outriggers (`3400..3800`) | All 8 sequential Telehandler objectives | 2500 | Yes |
| 6 | `utility_trench_site_06` | `LEVEL 6 — UTILITY TRENCH EXCAVATION & CONDUIT LAYING` | `excavator` / — | 1. `m6_obj_1_break`<br>2. `m6_obj_2_excavate`<br>3. `m6_obj_3_pipe` | Break `m6_slab_01` (`1650..1950`) with Breaker; dig trench (`2000..2800`) to `60px` & dump (`3200..3600`); grapple & place `m6_pipe_01` (`1200..1550` -> `2150..2650`) | Slab cleared, `>= 3000` vol & `>= 60px` depth, pipe placed | 3000 | Yes |
| 7 | `heavy_haul_site_07` | `LEVEL 7 — HEAVY HAUL TRUCK & LOWBOY TRAILER EQUIPMENT TRANSPORT` | `heavyHaul` / — | 1. `m7_obj_1_position_depot`<br>2. `m7_obj_2_load_equipment`<br>3. `m7_obj_3_secure_straps`<br>4. `m7_obj_4_transport_route`<br>5. `m7_obj_5_unload_delivery` | Drive to `900..1700`; deploy ramps & load `heavy_excavator_cargo`; lock straps & retract ramps; haul to `4300..5200`; release straps, lower ramps & unload | All 5 sequential Heavy Haul objectives | 3500 | Yes |
| 8 | `mobile_crane_site_08` | `LEVEL 8 — MOBILE CRANE HEAVY LIFTING & STRUCTURAL PLACEMENT` | `mobileCrane` / — | 1. `m8_obj_1_position_site`<br>2. `m8_obj_2_deploy_outriggers`<br>3. `m8_obj_3_slew_lower_hook`<br>4. `m8_obj_4_attach_load`<br>5. `m8_obj_5_transport_beam`<br>6. `m8_obj_6_place_erection` | Drive to `1400..2100`; deploy outriggers; slew/extend & lower hook over `steel_beam_01` (`1750`); attach; hoist & move to `3800..5000`; release beam | All 6 sequential Mobile Crane objectives | 4000 | Yes |
| 9 | `quarry_haul_site_09` | `LEVEL 9 — QUARRY AGGREGATE HAULAGE` | `dumpTruck` / `excavator` | `m9_obj_1_position_loading` .. `m9_obj_4_unload_dump` | Position at `1100..1700`; Excavator loads `2600` vol; haul to `3700..4300`; tip bed | `2600` loaded, `1690` dumped | 4200 | Yes |
| 10 | `highway_subgrade_10` | `LEVEL 10 — HIGHWAY SUBGRADE CUT` | `excavator` / — | `m10_obj_1_break`, `_2_excavate`, `_3_grade`, `_4_place` | Break `m10_rubble_01` (`1550`); dig `1900..2700` (`65px`, `3500` vol) & dump (`3100..3600`); grade (`50%`); place `m10_pipe_01` (`1150`) | All 4 sequential Excavator tasks | 4400 | Yes |
| 11 | `steel_yard_lift_11` | `LEVEL 11 — STEEL YARD PALLET STAGING` | `telehandler` / — | `m11_obj_1_familiarization` .. `m11_obj_8_challenge_park` | Staging lane check; align/lift `brick_pallet_01` (`1000`); scaffold (`2050`); rebar (`2600` -> `3150`); park (`3600`) | All 8 sequential Telehandler tasks | 4600 | Yes |
| 12 | `bridge_abutment_12` | `LEVEL 12 — BRIDGE ABUTMENT FOOTING` | `excavator` / — | `m12_obj_1_break`, `_2_excavate`, `_3_grade`, `_4_place` | Break `m12_rubble_01` (`1700`); dig `2100..2900` (`75px`, `4000` vol) & dump (`3300..3800`); grade (`50%`); place `m12_pipe_01` (`1250`) | All 4 sequential Excavator tasks | 4800 | Yes |
| 13 | `viaduct_girder_haul_13` | `LEVEL 13 — VIADUCT EQUIPMENT HAUL` | `heavyHaul` / — | `m13_obj_1_position_depot` .. `m13_obj_5_unload_delivery` | Load `heavy_excavator_cargo` at `900..1700`; secure straps; haul to `4300..5200`; unload | All 5 sequential Heavy Haul tasks | 5000 | Yes |
| 14 | `earthworks_convoy_14` | `LEVEL 14 — BULK EARTHWORKS CONVOY` | `dumpTruck` / `excavator` | `m14_obj_1_position_loading` .. `m14_obj_4_unload_dump` | Position at `1050..1650`; Excavator loads `2800` vol; haul to `3800..4400`; tip bed | `2800` loaded, `1820` dumped | 5200 | Yes |
| 15 | `tower_truss_erection_15` | `LEVEL 15 — TOWER TRUSS RIGGING` | `mobileCrane` / — | `m15_obj_1_position_site` .. `m15_obj_6_place_erection` | Pad `1400..2100`; outriggers; rig `steel_beam_01` (`1750`); hoist & place in `3800..5000` | All 6 sequential Crane tasks | 5400 | Yes |
| 16 | `storm_drain_cut_16` | `LEVEL 16 — STORM DRAINAGE CORRIDOR` | `excavator` / — | `m16_obj_1_break`, `_2_excavate`, `_3_grade`, `_4_place` | Break `m16_rubble_01` (`1800`); dig `2200..3000` (`70px`, `4200` vol) & dump (`3400..3900`); grade (`50%`); place `m16_pipe_01` (`1350`) | All 4 sequential Excavator tasks | 5600 | Yes |
| 17 | `depot_logistics_17` | `LEVEL 17 — DEPOT MATERIAL DISTRIBUTION` | `telehandler` / — | `m17_obj_1_familiarization` .. `m17_obj_8_challenge_park` | Staging lane; `brick_pallet_01` (`1000`) -> scaffold (`2100`); rebar (`2600` -> `3200`); park (`3600`) | All 8 sequential Telehandler tasks | 5800 | Yes |
| 18 | `tunnel_portal_haul_18` | `LEVEL 18 — TUNNEL PORTAL SPOIL HAUL` | `dumpTruck` / `excavator` | `m18_obj_1_position_loading` .. `m18_obj_4_unload_dump` | Position at `1000..1600`; Excavator loads `3000` vol; haul to `3900..4500`; tip bed | `3000` loaded, `1950` dumped | 6000 | Yes |
| 19 | `pier_cap_rigging_19` | `LEVEL 19 — BRIDGE PIER CAP LIFT` | `mobileCrane` / — | `m19_obj_1_position_site` .. `m19_obj_6_place_erection` | Pad `1400..2100`; outriggers; rig `steel_beam_01` (`1750`); hoist & place in `3900..5000` | All 6 sequential Crane tasks | 6200 | Yes |
| 20 | `plant_demolition_20` | `LEVEL 20 — INDUSTRIAL PLANT CLEARANCE` | `excavator` / — | `m20_obj_1_break`, `_2_excavate`, `_3_grade`, `_4_place` | Break `m20_rubble_01` (`1850`); dig `2300..3100` (`80px`, `4500` vol) & dump (`3500..4000`); grade (`50%`); place `m20_pipe_01` (`1400`) | All 4 sequential Excavator tasks | 6400 | Yes |
| 21 | `machinery_relocation_21` | `LEVEL 21 — HEAVY PLANT RELOCATION` | `heavyHaul` / — | `m21_obj_1_position_depot` .. `m21_obj_5_unload_delivery` | Load `heavy_excavator_cargo` at `900..1700`; secure straps; haul to `4400..5200`; unload | All 5 sequential Heavy Haul tasks | 6600 | Yes |
| 22 | `dam_spillway_haul_22` | `LEVEL 22 — SPILLWAY ROCKFILL HAUL` | `dumpTruck` / `excavator` | `m22_obj_1_position_loading` .. `m22_obj_4_unload_dump` | Position at `1050..1650`; Excavator loads `3200` vol; haul to `3750..4350`; tip bed | `3200` loaded, `2080` dumped | 6800 | Yes |
| 23 | `highrise_core_lift_23` | `LEVEL 23 — HIGH-RISE CORE STEEL LIFT` | `mobileCrane` / — | `m23_obj_1_position_site` .. `m23_obj_6_place_erection` | Pad `1400..2100`; outriggers; rig `steel_beam_01` (`1750`); hoist & place in `3850..5000` | All 6 sequential Crane tasks | 7000 | Yes |
| 24 | `precast_yard_stack_24` | `LEVEL 24 — PRECAST YARD STACKING` | `telehandler` / — | `m24_obj_1_familiarization` .. `m24_obj_8_challenge_park` | Staging lane; `brick_pallet_01` (`1000`) -> scaffold (`2000`); rebar (`2600` -> `3100`); park (`3600`) | All 8 sequential Telehandler tasks | 7200 | Yes |
| 25 | `pipeline_corridor_25` | `LEVEL 25 — TRUNK PIPELINE CORRIDOR` | `excavator` / — | `m25_obj_1_break`, `_2_excavate`, `_3_grade`, `_4_place` | Break `m25_rubble_01` (`1650`); dig `2050..2850` (`75px`, `4600` vol) & dump (`3250..3750`); grade (`50%`); place `m25_pipe_01` (`1200`) | All 4 sequential Excavator tasks | 7400 | Yes |
| 26 | `expressway_ballast_26` | `LEVEL 26 — EXPRESSWAY BALLAST HAUL` | `dumpTruck` / `excavator` | `m26_obj_1_position_loading` .. `m26_obj_4_unload_dump` | Position at `1000..1600`; Excavator loads `3400` vol; haul to `3650..4250`; tip bed | `3400` loaded, `2210` dumped | 7600 | Yes |
| 27 | `turbine_transport_27` | `LEVEL 27 — INDUSTRIAL TURBINE HAUL` | `heavyHaul` / — | `m27_obj_1_position_depot` .. `m27_obj_5_unload_delivery` | Load `heavy_excavator_cargo` at `900..1700`; secure straps; haul to `4350..5200`; unload | All 5 sequential Heavy Haul tasks | 7800 | Yes |
| 28 | `roof_truss_hoist_28` | `LEVEL 28 — LONG-SPAN ROOF TRUSS HOIST` | `mobileCrane` / — | `m28_obj_1_position_site` .. `m28_obj_6_place_erection` | Pad `1400..2100`; outriggers; rig `steel_beam_01` (`1750`); hoist & place in `3900..5000` | All 6 sequential Crane tasks | 8000 | Yes |
| 29 | `interchange_earth_29` | `LEVEL 29 — INTERCHANGE BULK EARTH HAUL` | `dumpTruck` / `excavator` | `m29_obj_1_position_loading` .. `m29_obj_4_unload_dump` | Position at `1000..1600`; Excavator loads `3600` vol; haul to `3800..4400`; tip bed | `3600` loaded, `2340` dumped | 8500 | Yes |
| 30 | `mega_tower_finale_30` | `LEVEL 30 — MEGA TOWER CROWN LIFT` | `mobileCrane` / — | `m30_obj_1_position_site` .. `m30_obj_6_place_erection` | Pad `1400..2100`; outriggers; rig `steel_beam_01` (`1750`); hoist & place in `4000..5100` | All 6 sequential Crane tasks | 10000 | Yes |

---

## 3. Detailed Level 6 Verification (`utility_trench_site_06`)

Inspected `MissionConfig.mission06UtilityExcavationSite()` (`lib/game/missions/mission_config.dart:926-995`), `ConstructionWorld._registerObjectsForMission` (`lib/game/world/construction_world.dart:455-545`), `AttachmentInteractionController` (`lib/game/components/excavator/attachments/attachment_interaction_controller.dart:22-178`), and `ConstructionObjectiveTracker` (`lib/game/missions/objectives/construction_objective_tracker.dart:117-144`):

- **Vehicle:** `VehicleType.excavator`; no Backhoe Loader component, asset, or fallback is spawned or preloaded.
- **Objective 1 (`m6_obj_1_break`):** Spawns breakable `m6_slab_01` (`concreteRubble`) at `X = 1800.0` (`1650..1950`). `performBreakerAction()` invokes `AttachmentInteractionController.performBreakerAction()`, triggering `processBreakerImpact()` and `missionManager.recordDebrisClear()`.
- **Objective 2 (`m6_obj_2_excavate`):** Prerequisites gate until `m6_obj_1_break` completes. Real terrain digging (`terrain.digWithBucket`) emits `ExcavationDigEvent`, which checks both `removedVolume >= 3000.0` AND `maxDepthPx >= 60.0` (`construction_objective_tracker.dart:121-123`). Dumping into `3200..3600` emits `ExcavationDumpEvent`.
- **Objective 3 (`m6_obj_3_pipe`):** Prerequisites gate until `m6_obj_2_excavate` completes. Spawns grippable `m6_pipe_01` (`concretePipe`) at `X = 1375.0` (`1200..1550`). `performGrappleAction()` grabs and releases into `2150..2650` via `recordPrecisionPlace()`.
- **UI & Reward:** `MissionCardWidget` and `MissionBriefingOverlayWidget` display all 3 tasks; completion awards `3000` coins.

---

## 4. Levels 9–30 Individual Gameplay Verification

- **Excavator levels (`10, 12, 16, 20, 25`):** Each has unique rubble/pipe object IDs (`m${n}_rubble_01`, `m${n}_pipe_01`), distinct trench/disposal spans, depths (`65..80px`), volumes (`3500..4600`), and environments. All 4 objective types (`obstacleClearing`, `excavation`, `roadbedPreparation`, `precisionPlacement`) are executed by implemented `AttachmentInteractionController`, `digWithBucket`/`dumpToZone`, and `performContextualInteraction()`.
- **Dump Truck levels (`9, 14, 18, 22, 26, 29`):** Each spawns companion `VehicleType.excavator` at `loadMinX - 280.0` and uses distinct loading/dump zones and cargo targets (`2600..3600`). `ConstructionWorld` matches `_objBySuffix` for `_1_position_loading`, `_2_receive_cargo`, `_3_transport_cargo`, and `_4_unload_dump` using real bucket-to-truck transfer and bed-tip soil discharge.
- **Telehandler levels (`11, 17, 24`):** Each spawns `brick_pallet_01` and `rebar_grid_01` and uses `_objBySuffix` across `performTelehandlerInteract` and `ConstructionWorld.update` for all 8 sequential tasks.
- **Heavy Haul levels (`13, 21, 27`):** Each spawns `heavy_excavator_cargo` and uses `_objBySuffix` across `performHeavyHaulLoadEquipment`, `performHeavyHaulUnloadEquipment`, and `ConstructionWorld.update` for all 5 sequential tasks.
- **Mobile Crane levels (`15, 19, 23, 28, 30`):** Each spawns `steel_beam_01` and uses `_objBySuffix` across `performMobileCraneHookAction` and `ConstructionWorld.update` for all 6 sequential tasks.

---

## 5. Read-Only Verification Test Results

Executed `flutter test --no-pub test/stage18_1_2_thirty_level_campaign_test.dart test/stage18_1_vehicle_lifecycle_test.dart test/campaign_ui_integration_test.dart test/phase4_end_to_end_audit_test.dart`:
- **Result:** **28/28 passed** (exit code 0, 14s).
- **Verified against real production registry (`CampaignConfig.thirtyLevels()`):**
  - `totalMissions == 30`, all 30 `missionId`s unique (`Levels 1–30`).
  - Zero `VehicleType.backhoeLoader` or `VehicleType.cementMixer` assignments.
  - All 30 levels unlocked immediately (`isMissionUnlocked == true`, `MissionCardStatus.unlocked`).
  - `MissionSelectionOverlayWidget` renders all 30 `MissionCardWidget`s with zero layout exceptions.
  - Levels 1–5, 7–8 end-to-end gameplay, persistence, soil conservation, and rewards pass without regression.
