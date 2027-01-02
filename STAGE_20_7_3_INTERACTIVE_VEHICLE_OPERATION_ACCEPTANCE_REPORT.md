# STAGE 20.7.3 — INTERACTIVE VEHICLE OPERATION ACCEPTANCE REPORT

**Project:** `C:\Users\sk\Desktop\ashrafprojects\construction_simulator`  
**Status:** PASS (All 5 Active Vehicles Verified — No Physical-Device Testing Performed)

---

## 1. Files Changed & Rationale

1. **`lib/game/components/vehicles/heavy_haul/heavy_haul_component.dart`**
   - Exposed `bool get isCargoTransitioning => _isCargoTransitioning;` so `ConstructionWorld` can query whether the lowboy ramp-unload animation is still in progress.
2. **`lib/game/missions/mission_zones_component.dart`**
   - Added `isObjectTransitioningInVehicle` callback to `_renderMissionProps` so `heavy_excavator_cargo` is not duplicated on the ground while `LowboyTrailerComponent` animates it down the ramp.
   - Updated `brick_pallet_01` ground prop rendering to match the wood-base + fork-tine pocket + brick-stack appearance of `TelehandlerForkPayloadVisual`.
3. **`lib/game/world/construction_world.dart`**
   - Wired `isObjectTransitioningInVehicle: (id) => id == 'heavy_excavator_cargo' && heavyHaul.isCargoTransitioning` on `MissionZonesComponent`.
4. **`test/stage20_7_3_interactive_acceptance_test.dart`**
   - Added end-to-end interactive acceptance tests (valid & invalid interactions, state reversals, quantity conservation, parent/child attachment & release, world-position preservation, zero duplicates) and 7-step ordered frame capture across all 5 active vehicles.

---

## 2. Interactive Vehicle Operation Sequences & Evidence

### 1. Excavator — **PASS**
- **Sequence (`verification/stage20_7_3/excavator/01_init.png` .. `07_final.png`):**
  1. `01_init.png`: Idle pose, `bucketSoil.currentVolume == 0.0` (invalid air `dig` removes `0.0`).
  2. `02_approach.png`: Boom/stick/bucket lowered to terrain surface.
  3. `03_collect.png`: `terrain.digWithBucket(...)` + `bucketSoil.collect(...)` fills bucket with real soil.
  4. `04_lift_swing.png`: `operatorInput.boomRaise` + `cabinRight` lifts loaded bucket and swings upper structure (`cabinAngleDeg > 0`).
  5. `05_dump_pour.png`: `operatorInput.bucketOpen` + `dump` pours soil progressively into `SoilDepositStore`.
  6. `06_detach_reattach.png`: `equipAttachment(grapple)` leaves `standardBucket` in `detachedAttachments` at its world `(worldX, groundY)`, `unlockAndDetachCurrent()` transitions `unlocking -> detached`.
  7. `07_final.png`: `equipAttachment(standardBucket)` reattaches bucket (`couplerPhase == locked`) and removes it from `detachedAttachments`.

### 2. Dump Truck — **PASS**
- **Sequence (`verification/stage20_7_3/dump_truck/01_init.png` .. `07_final.png`):**
  1. `01_init.png`: `quarry_haul_site_09`, bed resting (`bedAngleRad == 0.0`), `cargoVolume == 0.0` (transfer rejected when bed is raised).
  2. `02_approach.png`: Excavator bucket (`2000.0` soil) positioned over bed.
  3. `03_loaded.png`: `transferSoilFromBucketToTruck()` transfers `2000.0` identically (`bucketSoil == 0.0`, `dt.cargoVolume == 2000.0`).
  4. `04_transport.png`: `dt.isDrivingForward = true` moves truck while `cargoVolume` remains `2000.0` inside bed.
  5. `05_bed_hoist_raised.png`: `dt.isRaisingBed = true` rotates bed (`bedAngleRad > 0.45`) and extends hoist.
  6. `06_unloading_pile.png`: `dt.isUnloadingCargo = true` discharges material through tailgate; `SoilDepositStore.totalDepositedVolume` delta matches `loadedVol - dt.cargoVolume` (`1e-3`).
  7. `07_final.png`: `dt.isLoweringBed = true` returns bed and hoist to `bedAngleRad == 0.0`.

### 3. Telehandler — **PASS**
- **Sequence (`verification/stage20_7_3/telehandler/01_init.png` .. `07_final.png`):**
  1. `01_init.png`: `telehandler_site_05`, staging lane (`performTelehandlerInteract()` rejected when far/unaligned).
  2. `02_align.png`: Drive + boom/fork alignment at `brick_pallet_01`.
  3. `03_pickup.png`: `performTelehandlerInteract()` attaches `brick_pallet_01` (`isCarried == true`, `th.isCarryingPayload == true`) to `TelehandlerForkCarriageComponent`.
  4. `04_transport.png`: Transport through route with `isRaisingBoom` keeping pallet attached to fork carriage transform.
  5. `05_destination.png`: Arrived at elevated scaffold zone (`x = 2000.0`).
  6. `06_placed.png`: `performTelehandlerInteract()` places and releases `brick_pallet_01` (`isPlaced == true`, `th.isCarryingPayload == false`).
  7. `07_final.png`: `th.input.isDrivingReverse = true` withdraws forks without dragging released pallet (`worldX` unchanged).

### 4. Heavy Haul — **PASS**
- **Sequence (`verification/stage20_7_3/heavy_haul/01_init.png` .. `07_final.png`):**
  1. `01_init.png`: `heavy_haul_site_07` at depot (`performHeavyHaulLoadEquipment()` rejected before ramps deploy).
  2. `02_ramps_deployed.png`: `hh.input.deployRamps = true` deploys ramps to `1.0`.
  3. `03_climbing_ramp.png`: `performHeavyHaulLoadEquipment()` transitions `heavy_excavator_cargo` up ramp with ramp-climb pitch (`isCargoLoaded == true`, `isTransportMovementAllowed == false` while unsecured).
  4. `04_secured_transport.png`: `secureCargo` + `retractRamps` enables transport (`isTransportMovementAllowed == true`) with tie-down straps visible.
  5. `05_delivery_ready.png`: Delivery zone (`x = 4650.0`), `releaseCargo` + `deployRamps`.
  6. `06_unloading_ramp.png`: `performHeavyHaulUnloadEquipment()` animates cargo down ramp without duplicate ground prop (`isObjectTransitioningInVehicle` guard).
  7. `07_final.png`: Cargo `isDelivered == true`, `retractRamps` returns `rampDeployRatio` to `0.0`.

### 5. Mobile Crane — **PASS**
- **Sequence (`verification/stage20_7_3/mobile_crane/01_init.png` .. `07_final.png`):**
  1. `01_init.png`: `mobile_crane_site_08` at crane pad (`performMobileCraneHookAction()` rejected before outriggers/cable lowering).
  2. `02_outriggers_lowered.png`: `deployOutriggers` + `extendBoom` + `lowerHook` (`isOutriggerDeployed == true`, `cableLengthPx > 60.0`).
  3. `03_attached.png`: `performMobileCraneHookAction()` attaches `steel_beam_01` (`isCarried == true`, `mc.isCarryingCargo == true`).
  4. `04_lifted.png`: `raiseHook` lifts beam with taut cable + twin rigging slings connected.
  5. `05_erection_zone.png`: Positioned at erection zone (`x = 4200.0`).
  6. `06_released.png`: `lowerHook` + `performMobileCraneHookAction()` places and releases `steel_beam_01` (`isPlaced == true`, `mc.isCarryingCargo == false`).
  7. `07_final.png`: `raiseHook` retracts cable back to `~30.0` px.

---

## 3. Automated Verification Results

- **`flutter analyze --no-pub`:** **0 errors**, 2 pre-existing `unused_local_variable` warnings (`test/stage15_2_digging_deformation_test.dart:460`, `test/stage15_3_soil_collection_test.dart:703`).
- **`flutter test --no-pub --concurrency=1` (all 110 test files, run sequentially in 2 batches of 55 files):**
  - Batch 1 (`0..54`): **237/237 passed**
  - Batch 2 (`55..109`): **296/296 passed**
  - **Total: 533/533 passed**, 0 failed, 0 skipped.

---

## 4. Boundary & Preservation Confirmation

- All 30 campaign levels remain unlocked and selectable; Stage 20.7 slope terrain profiles remain intact.
- Cement Mixer and Backhoe Loader remain paused.
- Construction Simulator 2, `C:\Users\sk\Desktop\construction_asset_processor`, player save data, mission rewards, and `pubspec.yaml` were not modified.
- No physical-device testing was performed.
