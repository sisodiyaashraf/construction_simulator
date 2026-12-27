# STAGE 18.1.1 — INDEPENDENT VEHICLE LIFECYCLE & ALL-LEVEL ACCESS ACCEPTANCE AUDIT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Rollback Tag:** `pre-stage18-1-vehicle-lifecycle` (preserved)  
**Mode:** Strict Read-Only Independent Audit (no code, test, asset, manifest, or campaign data modified; no device testing)

---

## Executive Summary & Category Verdicts

| Audit Category | Verdict | Summary |
|---|---|---|
| 1. All 30 Campaign Levels & Immediate Access | **HOLD** | `MissionRegistry` (`lib/game/missions/mission_registry.dart:19-35`) currently defines **8** campaign levels, not 30. All registered levels have zero progression/star/wallet locks (`PASS` on unlock policy), but Levels 9–30 do not exist in `MissionRegistry` yet. |
| 2. Paused Vehicles (Backhoe & Cement Mixer) | **HOLD** | Zero Backhoe/Cement Mixer files were modified in Stage 18.1 (`PASS`), and Cement Mixer has 0 campaign assignments (`PASS`). **However**, Level 6 (`backhoe_site_06` at `mission_registry.dart:26`, `mission_config.dart:560-581`) remains immediately selectable and assigns `VehicleType.backhoeLoader` (`isCampaignEnabled: false`). |
| 3. Vehicle Lifecycle, Visibility & Persistence | **PASS** | All 7 IDs in `VehicleRegistry` map bi-directionally; garage state is isolated; Level 4 dual-vehicle visibility (`dumpTruck` + companion `excavator`) works; inputs release only on actual switches; independent positions & `groundY` persist cleanly. |
| 4. Asset Loading & Paused-Vehicle Exclusion | **PASS (with Level 6 caveat)** | `ConstructionGame.onLoad()` (`construction_game.dart:349-391`) excludes paused vehicles from startup preload unless active; `ensureVehicleAssetsReady` (`construction_world.dart:1385-1450`) loads required active vehicles on demand. Selecting Level 6 would still invoke `ensureVehicleAssetsReady(VehicleType.backhoeLoader)`. |
| 5. Campaign & Lifecycle Tests | **PASS** | `30 / 30` tests passed across `stage18_1_vehicle_lifecycle_test.dart`, `campaign_ui_integration_test.dart`, `stage15_5_campaign_progression_test.dart`, and `phase4_end_to_end_audit_test.dart`. |

**Overall Stage 18.1 Acceptance:** **HOLD** — Stage 18.1 vehicle lifecycle & unlock mechanics are solid, **but** full acceptance is blocked by two unresolved gaps: (1) only 8 of 30 levels are registered in `MissionRegistry`, and (2) Level 6 (`backhoe_site_06`) is unlocked while assigned to paused `VehicleType.backhoeLoader`.

---

## 1. File-Level Inspection of Stage 18.1 Changes

Verified via `git status -s` against `pre-stage18-1-vehicle-lifecycle`:
- **Added:** `lib/game/components/vehicles/vehicle_registry.dart`, `test/stage18_1_vehicle_lifecycle_test.dart`, `STAGE_18_0_PROJECT_AUDIT_AND_30_LEVEL_DESIGN.md`, `STAGE_18_1_VEHICLE_LIFECYCLE_REPORT.md`
- **Modified (`lib/`):** `game_asset_repository.dart`, `dump_truck_component.dart`, `heavy_haul_component.dart`, `mobile_crane_component.dart`, `telehandler_component.dart`, `vehicle_manager.dart`, `construction_game.dart`, `campaign_archive.dart`, `campaign_manager.dart`, `campaign_progress.dart`, `mission_config.dart`, `mission_registry.dart`, `construction_world.dart`
- **Modified (`test/`):** `phase4_end_to_end_audit_test.dart`, `stage15_5_campaign_progression_test.dart`, `stage16_0_environment_test.dart`

---

## 2. Complete 30-Level Assignment & Accessibility Table

| Level | Mission ID | Display Name (`shortTitle`) | Primary Vehicle | Companions | Selectable Immediately? | Starts Without Paused/Missing Vehicle? | Unavailable Mechanics / Notes |
|---|---|---|---|---|---|---|---|
| 1 | `foundation_excavation_01` | `MISSION 01 — FOUNDATION` | `excavator` | None | Yes | Yes | None |
| 2 | `roadside_trench_02` | `MISSION 02 — TRENCH` | `excavator` | None | Yes | Yes | None |
| 3 | `construction_clearance_03` | `MISSION 03 — CLEARANCE` | `excavator` | None | Yes | Yes | None |
| 4 | `dump_truck_site_04` | `LEVEL 4 — DUMP TRUCK` | `dumpTruck` | `excavator` | Yes | Yes | None |
| 5 | `telehandler_site_05` | `LEVEL 5 — TELEHANDLER` | `telehandler` | None | Yes | Yes | None |
| 6 | `backhoe_site_06` | `LEVEL 6 — BACKHOE LOADER` | `backhoeLoader` | None | Yes | **NO (Paused Vehicle)** | `VehicleType.backhoeLoader` is `isCampaignEnabled: false` (`vehicle_registry.dart:79`) yet assigned at `mission_config.dart:581` |
| 7 | `heavy_haul_site_07` | `LEVEL 7 — HEAVY HAUL` | `heavyHaul` | None | Yes | Yes | None |
| 8 | `mobile_crane_site_08` | `LEVEL 8 — MOBILE CRANE` | `mobileCrane` | None | Yes | Yes | None |
| 9–30 | *(Not registered)* | *(Not in `MissionRegistry`)* | — | — | **No** | **No** | `MissionRegistry.eightLevelCampaignMissions()` (`mission_registry.dart:20-29`) only defines Levels 1–8; `stage18_1_vehicle_lifecycle_test.dart:37-62` uses a synthetic test-only 30-level list |

- **Progression Lock Check:** `MissionRegistry.unlockRequirementLabel` (`mission_registry.dart:79`) returns `'Available'`; `CampaignManager._initFreshEntries` (`campaign_manager.dart:120-128`) and `isMissionUnlocked` (`campaign_manager.dart:141`) unlock all registered missions immediately without completion, star, or wallet gates.

---

## 3. Paused-Vehicle Dependency Findings

- **Backhoe Loader:** `git diff --name-only pre-stage18-1-vehicle-lifecycle -- lib/game/components/vehicles/backhoe_loader/ test/*backhoe*` returned empty (`0` modifications). However, Level 6 (`backhoe_site_06` in `mission_registry.dart:26` and `mission_config.dart:560-581`) still spawns `VehicleType.backhoeLoader` when selected.
- **Cement Mixer:** `git diff --name-only pre-stage18-1-vehicle-lifecycle -- lib/game/components/vehicles/cement_mixer/ test/*cement_mixer*` returned empty (`0` modifications). None of the 8 registered levels assign `VehicleType.cementMixer` (`0` dependencies).

---

## 4. Vehicle Lifecycle, Visibility, Persistence & Asset Loading Findings

- **7-Vehicle ID Mapping (`vehicle_registry.dart:41-120`):** All 7 IDs (`excavator`, `dump_truck`, `telehandler`, `backhoe_loader`, `heavy_haul`, `mobile_crane`, `cement_mixer`) map bi-directionally to `VehicleType` and `VehicleManager.parseVehicleType` (`vehicle_manager.dart:133-139`).
- **Visibility & Mounting (`vehicle_manager.dart:152-181`, `construction_world.dart:1282-1325`):** Switching via `selectVehicle(..., visibleVehicles: sceneVisible)` retains companion vehicles (Level 4 `dumpTruck` + `excavator`) without deleting unrelated vehicles.
- **Garage Isolation (`vehicle_registry.dart:130+`):** `GarageStateController` is decoupled from `MissionConfig.resolvedAssignedVehicle`; garage selection does not override mission vehicle assignment.
- **Input Release & Grounding (`construction_world.dart:1299-1339`):** `syncVehicleForActiveMission()` calls `selectVehicle()` (and thus `releaseAllInputs()`) only when `needsVehicleSwitch == true`; `_setVehicleGroundHeight()` updates `position.y` and `groundY` for the 5 active vehicles without overwriting independent `x` positions.
- **Asset Loading (`construction_game.dart:349-391`, `construction_world.dart:1385-1450`):** Paused vehicles (`backhoeLoader`, `cementMixer`) are excluded from startup preload unless required by the active mission/restored snapshot.

---

## 5. Automated Test Verification

Executed (read-only):
`flutter test --no-pub test/stage18_1_vehicle_lifecycle_test.dart test/campaign_ui_integration_test.dart test/stage15_5_campaign_progression_test.dart test/phase4_end_to_end_audit_test.dart -r expanded`
- **Result:** **`30` passed, `0` failed** (`duration: 19s`, exit code `0`).
