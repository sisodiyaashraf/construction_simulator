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
