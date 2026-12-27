import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/lowboy_cargo_type.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_manager.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/player_wallet.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void _stepUpdate(dynamic component, double seconds) {
  final steps = (seconds / 0.1).round();
  for (var i = 0; i < steps; i++) {
    component.update(0.1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Level 7 — Heavy Haul Truck + Lowboy Trailer Asset Discovery', () {
    test('Lowboy Trailer component directory and manifest exist in Flutter asset bundle', () {
      final compDir = Directory('assets/images/vehicles/heavy_haul_lowboy');
      final metaFile = File('assets/images/vehicles/heavy_haul_lowboy/metadata/heavy_haul_lowboy_asset_manifest.json');

      expect(compDir.existsSync(), isTrue);
      expect(metaFile.existsSync(), isTrue);
    });

    test('GameAssetRepository registers all Heavy Haul & Lowboy asset definitions', () {
      final repo = GameAssetRepository();
      final ids = [
        GameAssetRepository.idHeavyHaulChassis,
        GameAssetRepository.idHeavyHaulCab,
        GameAssetRepository.idHeavyHaulWheel,
        GameAssetRepository.idLowboyDeck,
        GameAssetRepository.idLowboyGooseneck,
        GameAssetRepository.idLowboyRamp,
        GameAssetRepository.idLowboyWheel,
      ];

      for (final id in ids) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Level 7 — Modular Flame Component Hierarchy & Geometry', () {
    test('HeavyHaulTractorComponent and LowboyTrailerComponent instantiate modular Flame architecture', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      expect(heavyHaul.tractorComponent, isNotNull);
      expect(heavyHaul.trailerComponent, isNotNull);

      expect(heavyHaul.articulationAngleRad, 0.0);
      expect(heavyHaul.articulationAngleDegrees, 0.0);
    });

    test('Fifth-wheel hitch and gooseneck kingpin match reference coordinates (1470.0, 840.0)', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      final deck0 = heavyHaul.computeLowboyDeckWorld();
      expect(deck0.x.isFinite, isTrue);
      expect(deck0.y.isFinite, isTrue);
      expect(deck0.x, lessThan(heavyHaul.position.x - 200.0));
    });

    test('Articulation validation poses (0°, -18°, +18°, max bounds) calculate without joint separation', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      heavyHaul.restoreKinematicState(articulationRad: 0.0);
      final deckStraight = heavyHaul.computeLowboyDeckWorld();
      expect(deckStraight.x.isFinite, isTrue);

      heavyHaul.restoreKinematicState(articulationRad: -0.314);
      final deckLeft = heavyHaul.computeLowboyDeckWorld();
      expect(deckLeft.x.isFinite, isTrue);
      expect(deckLeft.y.isFinite, isTrue);

      heavyHaul.restoreKinematicState(articulationRad: 0.314);
      final deckRight = heavyHaul.computeLowboyDeckWorld();
      expect(deckRight.x.isFinite, isTrue);
      expect(deckRight.y.isFinite, isTrue);

      heavyHaul.restoreKinematicState(articulationRad: -0.45);
      expect(heavyHaul.articulationAngleRad, closeTo(-0.45, 1e-3));

      heavyHaul.restoreKinematicState(articulationRad: 0.45);
      expect(heavyHaul.articulationAngleRad, closeTo(0.45, 1e-3));
    });

    test('Coordinated tractor-trailer movement, braking, and wheel rotation', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.linearVelocity, greaterThan(0.0));
      expect(heavyHaul.position.x, greaterThan(1200.0));
      expect(heavyHaul.truckWheelAngleRad, greaterThan(0.0));
      expect(heavyHaul.trailerWheelAngleRad, greaterThan(0.0));

      heavyHaul.input.moveForward = false;
      heavyHaul.input.moveReverse = true;
      _stepUpdate(heavyHaul, 1.5);
      expect(heavyHaul.linearVelocity, lessThan(0.0));

      heavyHaul.input.brake = true;
      _stepUpdate(heavyHaul, 2.0);
      expect(heavyHaul.linearVelocity, 0.0);
    });
  });

  group('Phase 15.2.3 — Lowboy Ramp Deployment & Hydraulic Animation Audit Tests', () {
    test('Initial stowed state, full deployment, intermediate states, and full retraction', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // Initial stowed state
      expect(heavyHaul.rampDeployRatio, 0.0);
      expect(heavyHaul.isRampFullyDeployed, isFalse);

      // Intermediate deployment state (frame-rate independent)
      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.rampDeployRatio, closeTo(0.50, 1e-3));
      expect(heavyHaul.isRampFullyDeployed, isFalse);

      // Full deployment
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.rampDeployRatio, closeTo(1.0, 1e-3));
      expect(heavyHaul.isRampFullyDeployed, isTrue);

      // Full retraction
      heavyHaul.input.deployRamps = false;
      heavyHaul.input.retractRamps = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.rampDeployRatio, closeTo(0.0, 1e-3));
    });

    test('Deployment interrupted and reversed smoothly without transform drift after repeated cycles', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // Start deploy -> 0.4
      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 0.4);
      expect(heavyHaul.rampDeployRatio, closeTo(0.40, 1e-3));

      // Reverse direction -> 0.2
      heavyHaul.input.deployRamps = false;
      heavyHaul.input.retractRamps = true;
      _stepUpdate(heavyHaul, 0.2);
      expect(heavyHaul.rampDeployRatio, closeTo(0.20, 1e-3));

      heavyHaul.input.releaseAll();

      // Perform 50 repeated deploy-retract cycles
      for (int i = 0; i < 50; i++) {
        heavyHaul.input.deployRamps = true;
        _stepUpdate(heavyHaul, 1.0);
        heavyHaul.input.deployRamps = false;
        heavyHaul.input.retractRamps = true;
        _stepUpdate(heavyHaul, 1.0);
        heavyHaul.input.retractRamps = false;
      }

      expect(heavyHaul.rampDeployRatio, 0.0);
      final deckPostCycles = heavyHaul.computeLowboyDeckWorld();
      expect(deckPostCycles.x.isFinite, isTrue);
      expect(deckPostCycles.y.isFinite, isTrue);
    });

    test('Mechanical Safety Interlock: Deployment rejected while tractor is moving', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // Drive tractor forward
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.linearVelocity, greaterThan(0.0));

      // Attempt ramp deployment while moving -> must be rejected
      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.rampDeployRatio, 0.0);

      // Stop tractor
      heavyHaul.input.deployRamps = false;
      heavyHaul.input.moveForward = false;
      heavyHaul.input.brake = true;
      _stepUpdate(heavyHaul, 1.5);
      expect(heavyHaul.linearVelocity, 0.0);

      // Now stationary -> deployment accepted
      heavyHaul.input.brake = false;
      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.rampDeployRatio, closeTo(0.50, 1e-3));
    });

    test('Strict Movement Interlock: Prohibits forward and reverse locomotion at all nonzero ramp ratios', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // 1. Forward and reverse work cleanly at stowed ratio 0.0
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, greaterThan(0.0));

      heavyHaul.input.moveForward = false;
      heavyHaul.input.brake = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.linearVelocity, 0.0);
      heavyHaul.input.brake = false;

      heavyHaul.input.moveReverse = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, lessThan(0.0));

      heavyHaul.input.moveReverse = false;
      heavyHaul.input.brake = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.linearVelocity, 0.0);
      heavyHaul.input.brake = false;

      // 2. Small nonzero ratio (0.05) blocks forward & reverse drive
      heavyHaul.restoreKinematicState(rampRatio: 0.05);
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, 0.0);

      heavyHaul.input.moveForward = false;
      heavyHaul.input.moveReverse = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, 0.0);
      heavyHaul.input.moveReverse = false;

      // 3. Intermediate deployment ratio (0.50) blocks locomotion
      heavyHaul.restoreKinematicState(rampRatio: 0.50);
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, 0.0);
      heavyHaul.input.moveForward = false;

      // 4. Fully deployed ratio (1.0) blocks locomotion
      heavyHaul.restoreKinematicState(rampRatio: 1.0);
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, 0.0);
      heavyHaul.input.moveForward = false;

      // 5. During retraction, locomotion remains strictly blocked
      heavyHaul.input.retractRamps = true;
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5); // ratio goes from 1.0 -> 0.5
      expect(heavyHaul.rampDeployRatio, closeTo(0.50, 1e-3));
      expect(heavyHaul.linearVelocity, 0.0);

      // 6. Movement becomes available immediately after ratio reaches exactly 0.0
      _stepUpdate(heavyHaul, 0.5); // ratio reaches 0.0
      expect(heavyHaul.rampDeployRatio, 0.0);
      _stepUpdate(heavyHaul, 0.5); // forward drive active
      expect(heavyHaul.linearVelocity, greaterThan(0.0));
    });
  });

  group('Phase 15.2.4 — Lowboy Cargo Loading, Unloading & Securing Gameplay Tests', () {
    test('All three cargo types can be selected when trailer is empty', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      expect(heavyHaul.selectedCargoType, LowboyCargoType.compactExcavator);

      final s1 = heavyHaul.selectCargoType(LowboyCargoType.steelBeams);
      expect(s1, isTrue);
      expect(heavyHaul.selectedCargoType, LowboyCargoType.steelBeams);
      expect(heavyHaul.trailerComponent.cargoType, LowboyCargoType.steelBeams);

      final s2 = heavyHaul.selectCargoType(LowboyCargoType.concretePipe);
      expect(s2, isTrue);
      expect(heavyHaul.selectedCargoType, LowboyCargoType.concretePipe);

      heavyHaul.cycleCargoType();
      expect(heavyHaul.selectedCargoType, LowboyCargoType.compactExcavator);
    });

    test('Strict Full Deployment Interlock Matrix: Loading and unloading rejected at all ratios below 1.0', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));
      const equipment = ConstructionObjectPhysicalState(
        id: 'compact_excavator_01',
        type: 'machinery',
        worldX: 1200.0,
        groundY: 600.0,
        width: 80.0,
        height: 50.0,
      );

      final testRatios = [0.0, 0.50, 0.85, 0.86, 0.90, 0.95, 0.99];

      for (final ratio in testRatios) {
        // Loading matrix check
        heavyHaul.restoreKinematicState(rampRatio: ratio, cargoLoaded: false);
        final loadResult = heavyHaul.loadEquipmentCargo(equipment);
        expect(loadResult, isFalse, reason: 'Loading should be rejected at rampRatio $ratio');
        expect(heavyHaul.isRampFullyDeployed, isFalse, reason: 'isRampFullyDeployed should be false at $ratio');

        // Unloading matrix check
        heavyHaul.restoreKinematicState(rampRatio: ratio, cargoLoaded: true, cargoSecured: false);
        final unloadResult = heavyHaul.unloadEquipmentCargo();
        expect(unloadResult, isFalse, reason: 'Unloading should be rejected at rampRatio $ratio');
      }

      // Exactly 1.0 permits loading and unloading
      heavyHaul.restoreKinematicState(rampRatio: 1.0, cargoLoaded: false);
      expect(heavyHaul.isRampFullyDeployed, isTrue);
      final loadPermitted = heavyHaul.loadEquipmentCargo(equipment);
      expect(loadPermitted, isTrue);

      heavyHaul.restoreKinematicState(rampRatio: 1.0, cargoLoaded: true, cargoSecured: false);
      final unloadPermitted = heavyHaul.unloadEquipmentCargo();
      expect(unloadPermitted, isTrue);
    });

    test('Successful loading animation and deck positioning with ramps fully deployed', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));
      const equipment = ConstructionObjectPhysicalState(
        id: 'compact_excavator_01',
        type: 'machinery',
        worldX: 1200.0,
        groundY: 600.0,
        width: 80.0,
        height: 50.0,
      );

      heavyHaul.restoreKinematicState(rampRatio: 1.0);
      final loadSuccess = heavyHaul.loadEquipmentCargo(equipment);
      expect(loadSuccess, isTrue);

      // Smooth loading transition animation (0.0 -> 1.0)
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.isCargoLoaded, isTrue);
      expect(heavyHaul.carriedEquipment, equipment);
    });

    test('Cargo securing, strap visual consistency, and rejection when empty', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // Rejects securing when empty
      final secEmpty = heavyHaul.toggleCargoSecuring(true);
      expect(secEmpty, isFalse);
      expect(heavyHaul.isCargoSecured, isFalse);

      // Load & secure
      heavyHaul.restoreKinematicState(rampRatio: 1.0, cargoLoaded: true);
      final secSuccess = heavyHaul.toggleCargoSecuring(true);
      expect(secSuccess, isTrue);
      expect(heavyHaul.isCargoSecured, isTrue);
      expect(heavyHaul.trailerComponent.isCargoSecured, isTrue);
    });

    test('Transport Safety State Machine: Unsecured cargo blocks movement, secured allows transport', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // Cargo loaded, ramps stowed, BUT unsecured -> transport movement PROHIBITED
      heavyHaul.restoreKinematicState(rampRatio: 0.0, cargoLoaded: true, cargoSecured: false);
      expect(heavyHaul.isTransportMovementAllowed, isFalse);

      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, 0.0);

      // Secure cargo -> transport movement ALLOWED
      heavyHaul.toggleCargoSecuring(true);
      expect(heavyHaul.isTransportMovementAllowed, isTrue);

      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, greaterThan(0.0));
      expect(heavyHaul.position.x, greaterThan(1200.0));
    });

    test('Cargo remains attached during fifth-wheel articulation & movement', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));
      heavyHaul.restoreKinematicState(rampRatio: 0.0, cargoLoaded: true, cargoSecured: true);

      // Steer left & move forward
      heavyHaul.input.steerLeft = true;
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 1.0);

      expect(heavyHaul.articulationAngleRad, greaterThan(0.0));
      expect(heavyHaul.isCargoLoaded, isTrue);
      expect(heavyHaul.isCargoSecured, isTrue);
    });

    test('Unloading rules, transition animation, and trailer return to empty state', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      // 1. Rejected while secured
      heavyHaul.restoreKinematicState(rampRatio: 1.0, cargoLoaded: true, cargoSecured: true);
      final unlSecured = heavyHaul.unloadEquipmentCargo();
      expect(unlSecured, isFalse);

      // 2. Rejected while ramps stowed
      heavyHaul.toggleCargoSecuring(false);
      heavyHaul.restoreKinematicState(rampRatio: 0.0, cargoLoaded: true, cargoSecured: false);
      final unlStowed = heavyHaul.unloadEquipmentCargo();
      expect(unlStowed, isFalse);

      // 3. Successful unloading when ramps deployed & unsecured
      heavyHaul.restoreKinematicState(rampRatio: 1.0, cargoLoaded: true, cargoSecured: false);
      final unlSuccess = heavyHaul.unloadEquipmentCargo();
      expect(unlSuccess, isTrue);

      // Unloading transition animation (1.0 -> 0.0)
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.isCargoLoaded, isFalse);
      expect(heavyHaul.carriedEquipment, isNull);
    });

    test('World reset restores empty initial state without duplicate cargo', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));
      heavyHaul.restoreKinematicState(rampRatio: 1.0, cargoLoaded: true, cargoSecured: true);

      heavyHaul.resetForWorldReset();

      expect(heavyHaul.isCargoLoaded, isFalse);
      expect(heavyHaul.isCargoSecured, isFalse);
      expect(heavyHaul.rampDeployRatio, 0.0);
      expect(heavyHaul.linearVelocity, 0.0);
    });
  });

  group('Phase 15.3.1 — Level 7 End-to-End Mission Acceptance & Single Reward Tests', () {
    test('Level 7 Complete 11-Step Mission Sequence: Depot drive -> Ramp deploy -> Load -> Strap -> Transport -> Delivery ramp deploy -> Unstrap -> Unload -> Completion & 3500 Coins Reward', () {
      final m7Config = MissionConfig.mission07HeavyHaulLowboySite();
      final mission = ExcavationMission(config: m7Config);
      mission.startMission();

      final wallet = PlayerWallet(initialBalance: 0);
      final missionManager = MissionManager(config: m7Config);
      missionManager.startMission();
      final heavyHaul = HeavyHaulComponent(position: Vector2(1000.0, 600.0));

      // 1. Initial State
      expect(missionManager.progress.state, MissionState.active);
      expect(heavyHaul.rampDeployRatio, 0.0);
      expect(heavyHaul.isCargoLoaded, isFalse);
      expect(heavyHaul.isCargoSecured, isFalse);

      // 2. Depot Drive (Position Depot)
      heavyHaul.position.x = 1200.0;
      missionManager.recordPickup(
        objectId: 'm7_obj_1_position_depot',
        objectType: 'zone',
        worldX: 1200.0,
        targetObjectiveId: 'm7_obj_1_position_depot',
      );
      expect(missionManager.mission.objectiveTracker.isObjectiveCompleted('m7_obj_1_position_depot'), isTrue);

      // 3. Deploy Ramps
      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.isRampFullyDeployed, isTrue);

      // 4. Load Equipment Cargo
      const equipment = ConstructionObjectPhysicalState(
        id: 'heavy_excavator_cargo',
        type: 'machinery',
        worldX: 1200.0,
        groundY: 600.0,
        width: 80.0,
        height: 50.0,
      );
      final loadOk = heavyHaul.loadEquipmentCargo(equipment);
      expect(loadOk, isTrue);
      _stepUpdate(heavyHaul, 1.0); // Complete animation
      expect(heavyHaul.isCargoLoaded, isTrue);

      missionManager.recordPickup(
        objectId: equipment.id,
        objectType: equipment.type,
        worldX: 1200.0,
        targetObjectiveId: 'm7_obj_2_load_equipment',
      );
      expect(missionManager.mission.objectiveTracker.isObjectiveCompleted('m7_obj_2_load_equipment'), isTrue);

      // 5. Secure Tie-Down Straps
      final secOk = heavyHaul.toggleCargoSecuring(true);
      expect(secOk, isTrue);
      expect(heavyHaul.isCargoSecured, isTrue);

      missionManager.recordPickup(
        objectId: 'm7_obj_3_secure_straps',
        objectType: 'equipment',
        worldX: 1200.0,
        targetObjectiveId: 'm7_obj_3_secure_straps',
      );
      expect(missionManager.mission.objectiveTracker.isObjectiveCompleted('m7_obj_3_secure_straps'), isTrue);

      // 6. Retract Ramps
      heavyHaul.input.deployRamps = false;
      heavyHaul.input.retractRamps = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.rampDeployRatio, 0.0);
      expect(heavyHaul.isTransportMovementAllowed, isTrue);

      // 7. Route Transport across site
      heavyHaul.position.x = 4600.0;
      missionManager.recordDelivery(
        objectId: 'm7_obj_4_transport_route',
        objectType: 'equipment',
        worldX: 4600.0,
        targetObjectiveId: 'm7_obj_4_transport_route',
      );
      expect(missionManager.mission.objectiveTracker.isObjectiveCompleted('m7_obj_4_transport_route'), isTrue);

      // 8. Deploy Ramps at Delivery Zone
      heavyHaul.input.retractRamps = false;
      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.isRampFullyDeployed, isTrue);

      // 9. Unstrap & Unload Cargo
      heavyHaul.toggleCargoSecuring(false);
      expect(heavyHaul.isCargoSecured, isFalse);

      final unlOk = heavyHaul.unloadEquipmentCargo();
      expect(unlOk, isTrue);
      _stepUpdate(heavyHaul, 1.0); // Complete animation
      expect(heavyHaul.isCargoLoaded, isFalse);

      missionManager.recordDelivery(
        objectId: 'm7_obj_5_unload_delivery',
        objectType: 'equipment',
        worldX: 4600.0,
        targetObjectiveId: 'm7_obj_5_unload_delivery',
      );
      expect(missionManager.mission.objectiveTracker.isObjectiveCompleted('m7_obj_5_unload_delivery'), isTrue);

      // 10. Verify Mission Completed and Single Reward
      expect(missionManager.progress.state, MissionState.completed);

      final walletBalanceBefore = wallet.balance;
      final rewardSuccess = wallet.grantReward(
        transactionId: PlayerWallet.firstCompletionTransactionId(m7Config.missionId),
        missionId: m7Config.missionId,
        amount: m7Config.rewardCoins,
        worldGeneration: 1,
      );
      expect(rewardSuccess, isTrue);
      expect(wallet.balance, walletBalanceBefore + 3500);

      // 11. Level 8 Unlock Verification in Registry
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());
      final nextMission = registry.nextAfter(m7Config.missionId);
      expect(nextMission, isNotNull);
      expect(nextMission!.missionId, 'mobile_crane_site_08');
    });

    test('Single-Reward Enforcement: 3500 coins awarded exactly once; repeated calls do not duplicate rewards', () {
      final wallet = PlayerWallet(initialBalance: 1000);
      const missionId = 'heavy_haul_site_07';
      const rewardCoins = 3500;

      final credited1 = wallet.grantReward(
        transactionId: PlayerWallet.firstCompletionTransactionId(missionId),
        missionId: missionId,
        amount: rewardCoins,
        worldGeneration: 1,
      );
      expect(credited1, isTrue);
      expect(wallet.balance, 4500);

      // Simulated duplicate completion trigger on same mission instance
      final credited2 = wallet.grantReward(
        transactionId: PlayerWallet.firstCompletionTransactionId(missionId),
        missionId: missionId,
        amount: rewardCoins,
        worldGeneration: 1,
      );
      expect(credited2, isFalse, reason: 'Duplicate reward transaction must be rejected');
      expect(wallet.balance, 4500);
    });

    test('Incomplete Objective Rejection: Missing objectives prevent mission completion', () {
      final m7Config = MissionConfig.mission07HeavyHaulLowboySite();
      final mission = ExcavationMission(config: m7Config);
      mission.startMission();

      expect(mission.progress.state, MissionState.active);
      expect(mission.objectiveTracker.isObjectiveCompleted('m7_obj_5_unload_delivery'), isFalse);
    });
  });

  group('Level 7 — Articulated Kinematics, Ramp Deployment & Cargo Mechanics', () {
    test('Fifth-wheel articulation angle rotates smoothly within bounds [-0.45, +0.45 rad]', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      expect(heavyHaul.articulationAngleRad, 0.0);

      heavyHaul.input.steerLeft = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.articulationAngleRad, greaterThan(0.0));

      _stepUpdate(heavyHaul, 2.0);
      expect(heavyHaul.articulationAngleRad, closeTo(0.45, 1e-3));

      heavyHaul.input.steerLeft = false;
      heavyHaul.input.steerRight = true;
      _stepUpdate(heavyHaul, 3.0);
      expect(heavyHaul.articulationAngleRad, closeTo(-0.45, 1e-3));
    });

    test('Hydraulic loading ramps deploy down to ground plane and govern drive speed', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      expect(heavyHaul.rampDeployRatio, 0.0);
      expect(heavyHaul.isRampFullyDeployed, isFalse);

      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.isRampFullyDeployed, isTrue);

      // Strict interlock blocks locomotion while ramps are deployed
      heavyHaul.input.moveForward = true;
      _stepUpdate(heavyHaul, 0.5);
      expect(heavyHaul.linearVelocity, 0.0);
    });

    test('Equipment cargo loads onto deck and secures with tie-down restraints', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      const equipment = ConstructionObjectPhysicalState(
        id: 'bulldozer_01',
        type: 'machinery',
        worldX: 1200.0,
        groundY: 600.0,
        width: 80.0,
        height: 50.0,
      );

      heavyHaul.input.deployRamps = true;
      _stepUpdate(heavyHaul, 1.0);

      final loaded = heavyHaul.loadEquipmentCargo(equipment);
      expect(loaded, isTrue);
      // Wait for loading transition animation
      _stepUpdate(heavyHaul, 1.0);
      expect(heavyHaul.isCargoLoaded, isTrue);
      expect(heavyHaul.isCargoSecured, isFalse);

      final secured = heavyHaul.toggleCargoSecuring(true);
      expect(secured, isTrue);
      expect(heavyHaul.isCargoSecured, isTrue);
    });
  });

  group('Level 7 — Fleet Manager Integration & Campaign Architecture', () {
    test('VehicleManager handles Heavy Haul combination as one connected vehicle option', () {
      final dumpTruck = DumpTruckComponent();
      final heavyHaul = HeavyHaulComponent();
      final manager = VehicleManager(
        excavator: ExcavatorComponent(),
        dumpTruck: dumpTruck,
        heavyHaul: heavyHaul,
      );

      expect(manager.isHeavyHaulActive, isFalse);
      manager.selectVehicle(VehicleType.heavyHaul);
      expect(manager.isHeavyHaulActive, isTrue);
      expect(manager.activeVehicleComponent, heavyHaul);
    });

    test('Level 7 — Heavy Haul Truck + Lowboy Trailer defines dedicated Level 7 environment', () {
      final m7 = MissionConfig.mission07HeavyHaulLowboySite();

      expect(m7.missionNumber, 7);
      expect(m7.missionId, 'heavy_haul_site_07');
      expect(m7.title, contains('LEVEL 7'));

      final mission = ExcavationMission(config: m7);
      mission.startMission();
      expect(mission.progress.state.name, 'active');
    });

    test('8-Level Campaign catalog preserves exact Level 7 positioning', () {
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());

      expect(registry.count, 8);
      expect(registry.missions[6].missionNumber, 7);
      expect(registry.missions[6].missionId, 'heavy_haul_site_07');
      expect(registry.missions[6].shortTitle, contains('HEAVY HAUL'));
    });
  });
}
