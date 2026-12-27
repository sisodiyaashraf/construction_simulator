# STAGE 18.1 — VEHICLE LIFECYCLE, SWITCHING & CAMPAIGN ACCESS REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Rollback Tag:** `pre-stage18-1-vehicle-lifecycle`  
**Device Testing:** Not performed (per Stage 18.1 instructions)

---

## 1. Updated Scope Decisions Applied

1. **Cement Mixer Paused:** No Cement Mixer files, assets, drum/roller mechanics, tests, or campaign integrations were modified or added.
2. **Backhoe Loader & Level 6 Paused:** No Backhoe Loader files, assets, controls, or Level 6 remediation work were modified; Backhoe is marked `isCampaignEnabled: false` in `VehicleRegistry` and is not a dependency of Stage 18.1 or the upcoming 30-level expansion.
3. **All Campaign Levels Immediately Unlocked:** Removed all sequential progression, prerequisite completion, star, and coin gates across `MissionRegistry`, `CampaignProgressSnapshot`, and `CampaignManager`. All registered levels (`1..N`) are unlocked immediately (`unlockRequirementLabel => 'Available'`), including legacy archives containing previously locked entries, while preserving reward coin grants, completion flags, and best results separately from level accessibility.
4. **Vehicle-Specific Mission Assignments Enforced:** Selecting any level loads that mission's designated primary vehicle (`MissionConfig.resolvedAssignedVehicle`) regardless of what vehicle was previously selected in the garage.

---

## 2. Implemented Fixes & Architecture Changes

### 2.1 Stable Vehicle Registry & Decoupled Garage State
- **Added [`lib/game/components/vehicles/vehicle_registry.dart`](lib/game/components/vehicles/vehicle_registry.dart):**
  - `VehicleDefinition` & `VehicleRegistry`: Stable string vehicle IDs (`excavator`, `dump_truck`, `telehandler`, `backhoe_loader`, `heavy_haul`, `mobile_crane`, `cement_mixer`) mapped bi-directionally to `VehicleType`, with `isCampaignEnabled` flags reflecting paused vehicles.
  - `GarageVehicleRecord` & `GarageStateController`: Manages garage showcase selection, ownership, unlocks, and 1–5 engine/hydraulics/capacity upgrade levels completely independent of `VehicleManager` and `MissionConfig.resolvedAssignedVehicle`. Switching a vehicle in the garage never removes other fleet records or overrides mission vehicle spawning.

### 2.2 Mutual Vehicle Hiding & Scoped Mounting
- **Updated [`lib/game/components/vehicles/vehicle_manager.dart`](lib/game/components/vehicles/vehicle_manager.dart):**
  - Replaced single-vehicle-only visibility with mission-scoped `_visibleVehicles` and `visibleVehiclesNotifier`.
  - `selectVehicle(..., visibleVehicles: ...)` retains co-present scene companions (such as Level 4's `VehicleType.excavator` companion alongside `VehicleType.dumpTruck`) without hiding or erasing other vehicles' state.
  - `parseVehicleType()` resolves both enum names and stable registry IDs.
- **Updated [`lib/game/world/construction_world.dart`](lib/game/world/construction_world.dart):**
  - Updated `_syncVehicleMountingFor(Set<VehicleType> requiredVehicles)` to mount only required scene vehicles cleanly while retaining all vehicle instances and independent states in `VehicleManager`.
  - Fixed `syncVehicleForActiveMission()` so repeated campaign/UI updates only call `vehicleManager.selectVehicle(...)` (which releases held inputs) when an actual vehicle switch is required, preventing mid-action input drops during continuous holds (`DIG`, `DUMP`, `FWD`, `RAMP UP`, `R-BRL`).

### 2.3 Independent Vehicle Positions, Terrain Grounding & Persistence
- **Updated [`lib/game/missions/mission_config.dart`](lib/game/missions/mission_config.dart):**
  - Added explicit `assignedVehicle`, `companionVehicles`, and `companionSpawnX` fields (`startingVehicleX`, `resolvedAssignedVehicle`, `requiredSceneVehicles`, `spawnXForVehicle(...)`). Level 4 declares `assignedVehicle: VehicleType.dumpTruck`, `companionVehicles: [VehicleType.excavator]`, and `companionSpawnX: {VehicleType.excavator: 950.0}`.
- **Updated in-scope vehicle components (`groundY` mutability):**
  - Made `groundY` mutable on `DumpTruckComponent`, `TelehandlerComponent`, `HeavyHaulComponent` (also exposing `activeSprites` / `hasResolvedSprites`), and `MobileCraneComponent`. (`BackhoeLoaderComponent` and `CementMixerComponent` were left untouched.)
  - Added `_setVehicleGroundHeight()` in `ConstructionWorld` and updated `ConstructionWorld.update(dt)` to keep all `sceneVisibleVehicles` grounded independently along `terrain.getTrackSupportHeightAt(comp.position.x)`.
- **Updated persistence in [`lib/game/world/construction_world.dart`](lib/game/world/construction_world.dart) & [`lib/game/missions/campaign_archive.dart`](lib/game/missions/campaign_archive.dart):**
  - `SoilStateSnapshot` (`vehicle_states`) now persists independent `*_x` coordinates for all 7 vehicles without collapsing them onto a single `initialX`, while `ConstructionWorld.onLoad()` preserves `restoredWorld.excavatorWorldX` precedence when `world_state.json` holds newer active-vehicle movement without soil mutations.
  - `CampaignSnapshot` adds optional backward-compatible `garage` serialization/restoration wired into `CampaignManager.garageStateProvider` and `CampaignManager.onGarageStateRestored`.

### 2.4 Asset Preloading
- **Updated [`lib/data/repositories/game_asset_repository.dart`](lib/data/repositories/game_asset_repository.dart) & [`lib/game/construction_game.dart`](lib/game/construction_game.dart):**
  - Added `GameAssetRepository.heavyHaulAssetIds` and updated `ConstructionGame.onLoad()` deferred preloading exclusions from `requiredSceneVehicles` and `soilStateArchiveBackend.loadedSnapshot?.activeVehicleType`.
  - Wired `ensureVehicleAssetsReady` for `VehicleType.heavyHaul` and `VehicleType.backhoeLoader`.

---

## 3. Files Modified & Created

### New Files
- `lib/game/components/vehicles/vehicle_registry.dart`
- `test/stage18_1_vehicle_lifecycle_test.dart`
- `STAGE_18_1_VEHICLE_LIFECYCLE_REPORT.md`

### Modified Production Files
- `lib/data/repositories/game_asset_repository.dart`
- `lib/game/components/vehicles/dump_truck/dump_truck_component.dart`
- `lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart`
- `lib/game/components/vehicles/mobile_crane/mobile_crane_component.dart`
- `lib/game/components/vehicles/telehandler/telehandler_component.dart`
- `lib/game/components/vehicles/vehicle_manager.dart`
- `lib/game/construction_game.dart`
- `lib/game/missions/campaign_archive.dart`
- `lib/game/missions/campaign_manager.dart`
- `lib/game/missions/campaign_progress.dart`
- `lib/game/missions/mission_config.dart`
- `lib/game/missions/mission_registry.dart`
- `lib/game/world/construction_world.dart`

### Modified Existing Test Files (Updated for Immediate All-Level Unlock Policy)
- `test/phase4_end_to_end_audit_test.dart`
- `test/stage15_5_campaign_progression_test.dart`
- `test/stage16_0_environment_test.dart`

*(No files inside `cement_mixer/` or `backhoe_loader/` were modified.)*

---

## 4. Verification Results

Executed after all final code edits:

1. **`flutter analyze --no-pub`**
   - Result: `0` errors; `2` pre-existing `unused_local_variable` warnings in untouched test files (`test/stage15_2_digging_deformation_test.dart:460:13` and `test/stage15_3_soil_collection_test.dart:703:13`).
   - All `lib/` files and `test/stage18_1_vehicle_lifecycle_test.dart`: `0` issues.

2. **`flutter test --no-pub --concurrency=1`** (Full sequential test suite)
   - Result: **`383` passed, `0` failed, `0` skipped** (`All tests passed!`, exit code `0`, duration `3m31s`).
   - Includes all `8 / 8` new regression tests in `test/stage18_1_vehicle_lifecycle_test.dart` covering unique/bi-directional vehicle IDs, garage isolation, HeavyHaul asset group completeness, immediate 30-level accessibility, legacy locked-save auto-unlocking, mission-assigned vehicle priority over garage selection, Level 4 dual-vehicle visibility/mounting, and cold-restart persistence of independent vehicle positions & garage upgrades.
