import '../../core/constants/game_constants.dart';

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
    required this.title,
    required this.shortTitle,
    required this.objectiveSummary,
    required this.excavationZone,
    required this.disposalZone,
    required this.requiredVolume,
    required this.rewardCoins,
  })  : assert(requiredVolume > 0.0),
        assert(rewardCoins >= 0);

  /// Stage 15.4 primary mission preset balanced around real bucket capacity (`2500.0`)
  /// and max trench depth (`110.0 px`). Requires multiple digging & dumping cycles.
  factory MissionConfig.mission01Foundation() => const MissionConfig(
        missionId: 'foundation_excavation_01',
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
          maxX: 1580.0,
          baseGroundY: GameConstants.groundSurfaceY,
          label: 'SOIL DISPOSAL',
        ),
        requiredVolume: 7000.0,
        rewardCoins: 500,
      );

  final String missionId;
  final String title;
  final String shortTitle;
  final String objectiveSummary;
  final ExcavationZoneConfig excavationZone;
  final DisposalZoneConfig disposalZone;
  final double requiredVolume;
  final int rewardCoins;

  double get requiredDepthPx => excavationZone.targetDepthPx;
}
