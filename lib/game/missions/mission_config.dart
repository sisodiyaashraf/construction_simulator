import '../../core/constants/game_constants.dart';
import '../environment/construction_environment_config.dart';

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
