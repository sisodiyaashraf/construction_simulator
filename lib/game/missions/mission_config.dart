import '../../core/constants/game_constants.dart';
import '../environment/construction_environment_config.dart';
import 'objectives/construction_objective_definition.dart';
import 'objectives/construction_objective_type.dart';

/// World-space horizontal & vertical target region for terrain excavation.
class ExcavationZoneConfig {
  const ExcavationZoneConfig({
    required this.minX,
    required this.maxX,
    required this.targetDepthPx,
    this.baseGroundY = GameConstants.groundSurfaceY,
  })  : assert(maxX > minX),
        assert(targetDepthPx > 0.0);

  final double minX;
  final double maxX;
  final double targetDepthPx;
  final double baseGroundY;

  double get width => maxX - minX;
  double get centerX => (minX + maxX) * 0.5;
  double get targetBottomY => baseGroundY + targetDepthPx;

  bool containsX(double worldX) => worldX >= minX && worldX <= maxX;
}

/// World-space horizontal soil disposal area outside the excavation zone.
class DisposalZoneConfig {
  const DisposalZoneConfig({
    required this.minX,
    required this.maxX,
    this.baseGroundY = GameConstants.groundSurfaceY,
    this.label = 'SOIL DISPOSAL',
  }) : assert(maxX > minX);

  final double minX;
  final double maxX;
  final double baseGroundY;
  final String label;

  double get width => maxX - minX;
  double get centerX => (minX + maxX) * 0.5;

  bool containsX(double worldX) => worldX >= minX && worldX <= maxX;
}

/// Immutable configuration defining a construction excavation mission.
class MissionConfig {
  const MissionConfig({
    required this.missionId,
    this.missionNumber = 1,
    required this.title,
    required this.shortTitle,
    required this.objectiveSummary,
    required this.excavationZone,
    required this.disposalZone,
    required this.requiredVolume,
    required this.rewardCoins,
    this.startingExcavatorX = GameConstants.defaultExcavatorX,
    this.environmentType = ConstructionEnvironmentType.foundationSite,
    this.customObjectives,
  })  : assert(missionNumber >= 1),
        assert(requiredVolume > 0.0),
        assert(rewardCoins >= 0);

  /// Stage 15.4 primary mission preset balanced around real bucket capacity (`2500.0`)
  /// and max trench depth (`110.0 px`). Requires multiple digging & dumping cycles.
  factory MissionConfig.mission01Foundation() => const MissionConfig(
        missionId: 'foundation_excavation_01',
        missionNumber: 1,
        title: 'MISSION 01 — FOUNDATION EXCAVATION',
        shortTitle: 'MISSION 01 — FOUNDATION',
        objectiveSummary:
            'Drive to the marked foundation pit, excavate down to the target depth, and haul excavated soil to the Soil Disposal zone.',
        excavationZone: ExcavationZoneConfig(
          minX: 280.0,
          maxX: 980.0,
          targetDepthPx: 70.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 1180.0,
          maxX: 1680.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'SOIL DISPOSAL',
        ),
        requiredVolume: 7000.0,
        rewardCoins: 500,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.foundationSite,
      );

  /// Stage 15.5 second mission: longer roadside utility trench farther east.
  factory MissionConfig.mission02RoadsideTrench() => const MissionConfig(
        missionId: 'roadside_trench_02',
        missionNumber: 2,
        title: 'MISSION 02 — ROADSIDE TRENCH',
        shortTitle: 'MISSION 02 — TRENCH',
        objectiveSummary:
            'Excavate the longer roadside trench to 55 px depth and haul excavated soil to the designated disposal pad.',
        excavationZone: ExcavationZoneConfig(
          minX: 1900.0,
          maxX: 3100.0,
          targetDepthPx: 55.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 3200.0,
          maxX: 3600.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'SOIL DISPOSAL',
        ),
        requiredVolume: 10000.0,
        rewardCoins: 750,
        startingExcavatorX: 1780.0,
        environmentType: ConstructionEnvironmentType.roadside,
      );

  /// Stage 15.5 third mission calibrated cleanly inside real verified bucket depth reach (`80.72 px`).
  factory MissionConfig.mission03ConstructionClearance() => const MissionConfig(
        missionId: 'construction_clearance_03',
        missionNumber: 3,
        title: 'MISSION 03 — CONSTRUCTION SITE CLEARANCE',
        shortTitle: 'MISSION 03 — CLEARANCE',
        objectiveSummary:
            'Clear soil across the main construction site to 75 px depth and deposit the full volume in the far disposal zone.',
        excavationZone: ExcavationZoneConfig(
          minX: 3700.0,
          maxX: 4900.0,
          targetDepthPx: 75.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 5100.0,
          maxX: 5650.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'SOIL DISPOSAL',
        ),
        requiredVolume: 15000.0,
        rewardCoins: 1200,
        startingExcavatorX: 3620.0,
        environmentType: ConstructionEnvironmentType.clearanceSite,
      );

  /// Stage 16.2 multi-objective site work scenario showcasing all 5 objective types.
  factory MissionConfig.mission04MultiObjectiveSite() => const MissionConfig(
        missionId: 'multi_objective_site_04',
        missionNumber: 4,
        title: 'MISSION 04 — MULTI-OBJECTIVE SITE WORK',
        shortTitle: 'MISSION 04 — MULTI-TASK',
        objectiveSummary:
            'Perform multi-task construction operations: excavate foundation pit, transport concrete pipe, clear rubble debris, and grade roadbed subgrade.',
        excavationZone: ExcavationZoneConfig(
          minX: 200.0,
          maxX: 800.0,
          targetDepthPx: 50.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 1000.0,
          maxX: 1400.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'SOIL DISPOSAL',
        ),
        requiredVolume: 4000.0,
        rewardCoins: 1500,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.clearanceSite,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm4_obj_excavation',
            title: 'Excavate Foundation Pit',
            description: 'Excavate soil in target zone and haul to disposal pad.',
            type: ConstructionObjectiveType.excavation,
            isMandatory: true,
            targetValue: 4000.0,
            unit: 'vol',
            minX: 200.0,
            maxX: 800.0,
            secondaryMinX: 1000.0,
            secondaryMaxX: 1400.0,
            targetDepthPx: 50.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_transport_pipe',
            title: 'Transport Utility Pipe',
            description: 'Pick up concrete pipe from depot and deliver to trench.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 1500.0,
            maxX: 1700.0,
            secondaryMinX: 2000.0,
            secondaryMaxX: 2400.0,
            targetObjectId: 'pipe_01',
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_clear_rubble',
            title: 'Clear Debris Pile',
            description: 'Clear obstacle rubble pile blocking site access.',
            type: ConstructionObjectiveType.obstacleClearing,
            isMandatory: true,
            targetValue: 2.0,
            unit: 'pcs',
            minX: 2500.0,
            maxX: 3000.0,
            targetObjectType: 'concreteRubble',
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_prep_roadbed',
            title: 'Prepare Roadbed Subgrade',
            description: 'Grade and compact subgrade across preparation zone.',
            type: ConstructionObjectiveType.roadbedPreparation,
            isMandatory: true,
            targetValue: 100.0,
            unit: '%',
            minX: 3100.0,
            maxX: 3700.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_precision_place',
            title: 'Precision Place Rebar',
            description: 'Place rebar grid precisely within target foundation slot.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: false,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3800.0,
            maxX: 4000.0,
            secondaryMinX: 4200.0,
            secondaryMaxX: 4400.0,
            targetObjectId: 'rebar_grid_01',
          ),
        ],
      );

  /// Stage 16.5 advanced multi-step mission demonstrating objective dependencies & material lifecycle.
  factory MissionConfig.mission05MultiStepSite() => const MissionConfig(
        missionId: 'multi_step_site_05',
        missionNumber: 5,
        title: 'MISSION 05 — ADVANCED MULTI-STEP SITE DEMOLITION & ERECTION',
        shortTitle: 'MISSION 05 — SEQUENTIAL',
        objectiveSummary:
            'Execute sequential multi-step site operations: break reinforced concrete wall, clear debris, transport structural steel, place steel beam, and complete trench excavation.',
        excavationZone: ExcavationZoneConfig(
          minX: 4000.0,
          maxX: 4800.0,
          targetDepthPx: 60.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 5000.0,
          maxX: 5400.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'SOIL DISPOSAL',
        ),
        requiredVolume: 5000.0,
        rewardCoins: 2000,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.clearanceSite,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm5_obj_1_break',
            title: '1. Break Concrete Wall',
            description: 'Shatter reinforced concrete wall using hydraulic breaker.',
            type: ConstructionObjectiveType.obstacleClearing,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 500.0,
            maxX: 800.0,
            targetObjectId: 'reinforced_wall_01',
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_2_clear',
            title: '2. Clear Shattered Debris',
            description: 'Clear remaining rubble debris from access corridor.',
            type: ConstructionObjectiveType.obstacleClearing,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 1000.0,
            maxX: 1400.0,
            targetObjectId: 'rubble_heap_01',
            prerequisiteObjectiveIds: ['m5_obj_1_break'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_3_transport',
            title: '3. Transport Steel Beam',
            description: 'Pick up structural steel beam from depot with grapple and transport to site.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 1600.0,
            maxX: 1900.0,
            secondaryMinX: 2200.0,
            secondaryMaxX: 2600.0,
            targetObjectId: 'beam_01',
            prerequisiteObjectiveIds: ['m5_obj_2_clear'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_4_place',
            title: '4. Place Structural Beam',
            description: 'Precision place structural beam into foundation slot.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 2200.0,
            maxX: 2600.0,
            secondaryMinX: 3000.0,
            secondaryMaxX: 3400.0,
            targetObjectId: 'beam_01',
            prerequisiteObjectiveIds: ['m5_obj_3_transport'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_5_excavate',
            title: '5. Excavate Utility Trench',
            description: 'Excavate soil in target trench zone and haul to disposal pad.',
            type: ConstructionObjectiveType.excavation,
            isMandatory: true,
            targetValue: 5000.0,
            unit: 'vol',
            minX: 4000.0,
            maxX: 4800.0,
            secondaryMinX: 5000.0,
            secondaryMaxX: 5400.0,
            targetDepthPx: 60.0,
            prerequisiteObjectiveIds: ['m5_obj_4_place'],
          ),
        ],
      );

  /// Level 4 — Dedicated Dump Truck Material Hauling & Ground Dumping Level.
  factory MissionConfig.mission04DumpTruckSite() => const MissionConfig(
        missionId: 'dump_truck_site_04',
        missionNumber: 4,
        title: 'LEVEL 4 — DUMP TRUCK MATERIAL TRANSPORTATION & GROUND DUMPING',
        shortTitle: 'LEVEL 4 — DUMP TRUCK',
        objectiveSummary:
            'Operate Dump Truck: drive empty truck, position at loading zone, receive soil/gravel cargo, transport across site route, raise dump body, and unload cargo.',
        excavationZone: ExcavationZoneConfig(
          minX: 1000.0,
          maxX: 1600.0,
          targetDepthPx: 50.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 3600.0,
          maxX: 4200.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'GROUND DUMPING ZONE',
        ),
        requiredVolume: 10000.0,
        rewardCoins: 2000,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.roadside,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm4_obj_1_position_loading',
            title: '1. Position Truck at Loading Zone',
            description: 'Drive Dump Truck forward and align at excavation loading pad.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 1000.0,
            maxX: 1600.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_2_receive_cargo',
            title: '2. Receive Soil / Gravel Cargo',
            description: 'Receive excavated soil cargo into Dump Truck cargo bed.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 5000.0,
            unit: 'vol',
            minX: 1000.0,
            maxX: 1600.0,
            prerequisiteObjectiveIds: ['m4_obj_1_position_loading'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_3_transport_cargo',
            title: '3. Transport Cargo Across Site',
            description: 'Drive loaded Dump Truck across site route to ground dumping zone.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3600.0,
            maxX: 4200.0,
            secondaryMinX: 3600.0,
            secondaryMaxX: 4200.0,
            prerequisiteObjectiveIds: ['m4_obj_2_receive_cargo'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm4_obj_4_unload_dump',
            title: '4. Elevate Bed & Unload Soil Pile',
            description: 'Raise hydraulic hoist dump body and unload soil cargo to form ground pile.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 5000.0,
            unit: 'vol',
            minX: 3600.0,
            maxX: 4200.0,
            secondaryMinX: 3600.0,
            secondaryMaxX: 4200.0,
            prerequisiteObjectiveIds: ['m4_obj_3_transport_cargo'],
          ),
        ],
      );

  /// Level 5 — Dedicated Telehandler Level (8 Sequential Material Handling Objectives).
  factory MissionConfig.mission05TelehandlerSite() => const MissionConfig(
        missionId: 'telehandler_site_05',
        missionNumber: 5,
        title: 'LEVEL 5 — TELEHANDLER HIGH-REACH PALLET & SCAFFOLDING PLACEMENT',
        shortTitle: 'LEVEL 5 — TELEHANDLER',
        objectiveSummary:
            'Operate Telehandler telescopic boom to pick up brick pallets, elevate payload over scaffolding, precision place rebar grid, and stabilize outriggers.',
        excavationZone: ExcavationZoneConfig(
          minX: 3000.0,
          maxX: 3600.0,
          targetDepthPx: 50.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 3800.0,
          maxX: 4200.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'HIGH-REACH SCAFFOLDING PLATFORM',
        ),
        requiredVolume: 4000.0,
        rewardCoins: 2500,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.clearanceSite,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm5_obj_1_familiarization',
            title: '1. Vehicle Familiarization',
            description: 'Start Telehandler, test steering, drive forward and reverse.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 500.0,
            maxX: 800.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_2_boom_ops',
            title: '2. Basic Boom Operation',
            description: 'Raise, lower, extend, and retract telescopic boom arm.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 500.0,
            maxX: 800.0,
            prerequisiteObjectiveIds: ['m5_obj_1_familiarization'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_3_fork_align',
            title: '3. Fork Alignment',
            description: 'Drive to depot and align fork tines with brick pallet slot.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 800.0,
            maxX: 1200.0,
            targetObjectId: 'brick_pallet_01',
            prerequisiteObjectiveIds: ['m5_obj_2_boom_ops'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_4_pickup_ground',
            title: '4. Ground-Level Pickup',
            description: 'Insert forks into brick pallet and lift payload safely off ground.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 800.0,
            maxX: 1200.0,
            targetObjectId: 'brick_pallet_01',
            prerequisiteObjectiveIds: ['m5_obj_3_fork_align'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_5_transport_route',
            title: '5. Material Transportation',
            description: 'Transport brick pallet across site route to delivery area.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 1400.0,
            maxX: 1800.0,
            prerequisiteObjectiveIds: ['m5_obj_4_pickup_ground'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_6_place_scaffold',
            title: '6. Elevated Platform Placement',
            description: 'Elevate telescopic boom and precision place brick pallet on scaffolding platform.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 1800.0,
            maxX: 2200.0,
            secondaryMinX: 1800.0,
            secondaryMaxX: 2200.0,
            targetObjectId: 'brick_pallet_01',
            prerequisiteObjectiveIds: ['m5_obj_5_transport_route'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_7_precision_rebar',
            title: '7. Precision Rebar Placement',
            description: 'Pick up heavy rebar grid and precision place into foundation slot.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 2400.0,
            maxX: 2800.0,
            secondaryMinX: 3000.0,
            secondaryMaxX: 3400.0,
            targetObjectId: 'rebar_grid_01',
            prerequisiteObjectiveIds: ['m5_obj_6_place_scaffold'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm5_obj_8_challenge_park',
            title: '8. Complete Challenge & Park',
            description: 'Retract boom, secure outriggers, and return Telehandler to parking zone.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3400.0,
            maxX: 3800.0,
            prerequisiteObjectiveIds: ['m5_obj_7_precision_rebar'],
          ),
        ],
      );

  /// Level 6 — Dedicated Backhoe Loader Level.
  factory MissionConfig.mission06BackhoeLoaderSite() => const MissionConfig(
        missionId: 'backhoe_site_06',
        missionNumber: 6,
        title: 'LEVEL 6 — BACKHOE LOADER EXCAVATION & FRONT LOADER HANDLING',
        shortTitle: 'LEVEL 6 — BACKHOE LOADER',
        objectiveSummary:
            'Operate Backhoe Loader: deploy stabilizers, excavate trench with rear boom, and scoop material with front loader.',
        excavationZone: ExcavationZoneConfig(
          minX: 2000.0,
          maxX: 2800.0,
          targetDepthPx: 60.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 3200.0,
          maxX: 3600.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'DISPOSAL ZONE',
        ),
        requiredVolume: 6000.0,
        rewardCoins: 3000,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.foundationSite,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm6_obj_1_stabilizers',
            title: '1. Deploy Stabilizer Legs',
            description: 'Position Backhoe Loader at trench and deploy rear hydraulic stabilizers.',
            type: ConstructionObjectiveType.obstacleClearing,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 5000.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm6_obj_2_rear_excavate',
            title: '2. Excavate Trench with Rear Boom',
            description: 'Operate rear excavator boom to dig soil in target trench zone.',
            type: ConstructionObjectiveType.excavation,
            isMandatory: true,
            targetValue: 3000.0,
            unit: 'vol',
            minX: 2000.0,
            maxX: 2800.0,
            secondaryMinX: 3200.0,
            secondaryMaxX: 3600.0,
            targetDepthPx: 60.0,
            prerequisiteObjectiveIds: ['m6_obj_1_stabilizers'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm6_obj_3_front_scoop',
            title: '3. Scoop Soil with Front Loader',
            description: 'Raise stabilizers, drive forward, and scoop soil into front loader bucket.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 2000.0,
            maxX: 2800.0,
            prerequisiteObjectiveIds: ['m6_obj_2_rear_excavate'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm6_obj_4_dump_disposal',
            title: '4. Unload Material at Disposal Pad',
            description: 'Transport soil across site and unload front bucket at disposal pad.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3200.0,
            maxX: 3600.0,
            secondaryMinX: 3200.0,
            secondaryMaxX: 3600.0,
            prerequisiteObjectiveIds: ['m6_obj_3_front_scoop'],
          ),
        ],
      );

  /// Level 7 — Dedicated Heavy Haul Truck + Lowboy Trailer Level.
  factory MissionConfig.mission07HeavyHaulLowboySite() => const MissionConfig(
        missionId: 'heavy_haul_site_07',
        missionNumber: 7,
        title: 'LEVEL 7 — HEAVY HAUL TRUCK & LOWBOY TRAILER EQUIPMENT TRANSPORT',
        shortTitle: 'LEVEL 7 — HEAVY HAUL',
        objectiveSummary:
            'Operate Heavy Haul Truck + Lowboy Trailer combination: deploy ramps, load heavy equipment, navigate route, and deliver to site.',
        excavationZone: ExcavationZoneConfig(
          minX: 1000.0,
          maxX: 1500.0,
          targetDepthPx: 40.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 4500.0,
          maxX: 5000.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'EQUIPMENT DELIVERY ZONE',
        ),
        requiredVolume: 5000.0,
        rewardCoins: 3500,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.roadside,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm7_obj_1_position_depot',
            title: '1. Position Truck at Equipment Depot',
            description: 'Drive Heavy Haul Truck to equipment staging depot.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2000.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm7_obj_2_load_equipment',
            title: '2. Deploy Ramps & Load Heavy Equipment',
            description: 'Lower hydraulic ramps and drive heavy equipment onto lowboy deck.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2000.0,
            prerequisiteObjectiveIds: ['m7_obj_1_position_depot'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm7_obj_3_secure_straps',
            title: '3. Engage Tie-Down Straps',
            description: 'Engage heavy-duty tie-down straps to secure cargo for transport.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2000.0,
            prerequisiteObjectiveIds: ['m7_obj_2_load_equipment'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm7_obj_4_transport_route',
            title: '4. Transport Equipment Across Site',
            description: 'Drive articulated tractor-trailer across site route to delivery zone.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3000.0,
            maxX: 5500.0,
            secondaryMinX: 3000.0,
            secondaryMaxX: 5500.0,
            prerequisiteObjectiveIds: ['m7_obj_3_secure_straps'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm7_obj_5_unload_delivery',
            title: '5. Deploy Ramps & Unload Equipment',
            description: 'Lower ramps and safely unload heavy equipment at delivery zone.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3000.0,
            maxX: 5500.0,
            secondaryMinX: 3000.0,
            secondaryMaxX: 5500.0,
            prerequisiteObjectiveIds: ['m7_obj_4_transport_route'],
          ),
        ],
      );

  /// Level 8 — Dedicated Mobile Crane Level.
  factory MissionConfig.mission08MobileCraneSite() => const MissionConfig(
        missionId: 'mobile_crane_site_08',
        missionNumber: 8,
        title: 'LEVEL 8 — MOBILE CRANE HEAVY LIFTING & STRUCTURAL ERECTION',
        shortTitle: 'LEVEL 8 — MOBILE CRANE',
        objectiveSummary:
            'Operate Mobile Crane: deploy outriggers, slew upper superstructure, extend telescopic boom, lower winch hook, and lift heavy structural beams.',
        excavationZone: ExcavationZoneConfig(
          minX: 1500.0,
          maxX: 2000.0,
          targetDepthPx: 40.0,
          baseGroundY: GameConstants.groundSurfaceY,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 4000.0,
          maxX: 4600.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'ERECTED STRUCTURE ZONE',
        ),
        requiredVolume: 4000.0,
        rewardCoins: 4000,
        startingExcavatorX: 0.0,
        environmentType: ConstructionEnvironmentType.clearanceSite,
        customObjectives: [
          ConstructionObjectiveDefinition(
            id: 'm8_obj_1_position_site',
            title: '1. Position Crane at Lifting Site',
            description: 'Drive Mobile Crane to structural erection site.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2500.0,
          ),
          ConstructionObjectiveDefinition(
            id: 'm8_obj_2_deploy_outriggers',
            title: '2. Deploy Outrigger Stabilizers',
            description: 'Deploy hydraulic outrigger support beams to ground pads.',
            type: ConstructionObjectiveType.obstacleClearing,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2500.0,
            prerequisiteObjectiveIds: ['m8_obj_1_position_site'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm8_obj_3_slew_lower_hook',
            title: '3. Slew Superstructure & Lower Hook',
            description: 'Slew upper carriage and lower winch cable hook to steel beam load.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2500.0,
            targetObjectId: 'steel_beam_01',
            prerequisiteObjectiveIds: ['m8_obj_2_deploy_outriggers'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm8_obj_4_attach_load',
            title: '4. Attach Heavy Beam Load',
            description: 'Attach heavy structural steel beam load onto winch hook.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 0.0,
            maxX: 2500.0,
            targetObjectId: 'steel_beam_01',
            prerequisiteObjectiveIds: ['m8_obj_3_slew_lower_hook'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm8_obj_5_transport_beam',
            title: '5. Lift & Transport Steel Beam',
            description: 'Lift beam clear of ground and transport across site to erection zone.',
            type: ConstructionObjectiveType.materialTransport,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3000.0,
            maxX: 5000.0,
            secondaryMinX: 3000.0,
            secondaryMaxX: 5000.0,
            targetObjectId: 'steel_beam_01',
            prerequisiteObjectiveIds: ['m8_obj_4_attach_load'],
          ),
          ConstructionObjectiveDefinition(
            id: 'm8_obj_6_place_erection',
            title: '6. Place Beam in Erection Slot',
            description: 'Lower winch hook and precision place structural beam in erection slot.',
            type: ConstructionObjectiveType.precisionPlacement,
            isMandatory: true,
            targetValue: 1.0,
            unit: 'pcs',
            minX: 3000.0,
            maxX: 5000.0,
            secondaryMinX: 3000.0,
            secondaryMaxX: 5000.0,
            targetObjectId: 'steel_beam_01',
            prerequisiteObjectiveIds: ['m8_obj_5_transport_beam'],
          ),
        ],
      );

  final String missionId;
  final int missionNumber;
  final String title;
  final String shortTitle;
  final String objectiveSummary;
  final ExcavationZoneConfig excavationZone;
  final DisposalZoneConfig disposalZone;
  final double requiredVolume;
  final int rewardCoins;
  final double startingExcavatorX;
  final List<ConstructionObjectiveDefinition>? customObjectives;

  /// Resolved list of data-driven objectives for this mission.
  List<ConstructionObjectiveDefinition> get objectives {
    if (customObjectives != null && customObjectives!.isNotEmpty) {
      return customObjectives!;
    }
    return [
      ConstructionObjectiveDefinition(
        id: '${missionId}_excavation_obj',
        title: 'Excavate & Dispose Soil',
        description: objectiveSummary,
        type: ConstructionObjectiveType.excavation,
        isMandatory: true,
        targetValue: requiredVolume,
        unit: 'vol',
        minX: excavationZone.minX,
        maxX: excavationZone.maxX,
        secondaryMinX: disposalZone.minX,
        secondaryMaxX: disposalZone.maxX,
        targetDepthPx: requiredDepthPx,
      ),
    ];
  }

  /// Stage 16.0 construction environment profile for this mission.
  ///
  /// Selection is driven entirely by mission configuration; rendering
  /// components only consume the resolved profile and never branch on
  /// mission IDs. Defaults to the foundation site so legacy/custom mission
  /// configs (including compact test configs) behave exactly as before.
  final ConstructionEnvironmentType environmentType;

  /// Resolved Stage 16.0 environment profile for scenery/terrain skin.
  ConstructionEnvironmentConfig get environment =>
      ConstructionEnvironmentConfig.forType(environmentType);

  double get requiredDepthPx => excavationZone.targetDepthPx;
}
