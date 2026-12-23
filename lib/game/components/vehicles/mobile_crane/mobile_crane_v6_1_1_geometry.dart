import 'dart:math' as math;

import 'package:flame/components.dart';

/// Calibrated Mobile Crane V6.1.1 geometry & manifest layout constants derived
/// directly from `assets/images/vehicles/mobile_crane_v6_1_1/metadata/v6_1_1_component_manifest.json`
/// and `v6_1_1_kinematics_and_connections.json` (`2560x1566` orthographic
/// right-facing elevation, `ground_baseline_y = 1443.5`).
class MobileCraneV611GeometrySpec {
  const MobileCraneV611GeometrySpec._();

  /// Reference canvas dimensions (px).
  static const double referenceWidthPx = 2560.0;
  static const double referenceHeightPx = 1566.0;

  /// V6.1.1 circular tyre outer diameter in reference px.
  static const double wheelMasterDiameterPx = 243.0;

  /// World-calibrated tyre diameter (matches `VehicleScaleConfig.mobileCrane`).
  static const double wheelWorldDiameterPx = 51.52;

  /// Uniform reference-to-world scale (`51.52 / 243.0`).
  static const double worldScale = wheelWorldDiameterPx / wheelMasterDiameterPx;

  /// Horizontal origin in reference px (midpoint between axle 1 and axle 5: (577.5 + 1948.5) / 2).
  static const double masterOriginX = 1263.0;

  /// Ground contact baseline Y in reference px (axle cy 1322.0 + radius 121.5).
  static const double masterGroundY = 1443.5;

  // ---------------------------------------------------------------------------
  // Carrier & 5 Wheel Axles (world_placement_xy + pivot_local_xy)
  // ---------------------------------------------------------------------------
  static const double chassisMasterX = 177.0;
  static const double chassisMasterY = 1073.0;

  static const double storagePanelsMasterX = 223.0;
  static const double storagePanelsMasterY = 1143.0;

  static const double ladderMasterX = 357.0;
  static const double ladderMasterY = 1091.0;

  static const double fuelTankMasterX = 975.0;
  static const double fuelTankMasterY = 1213.0;

  static const double exhaustMasterX = 1608.0;
  static const double exhaustMasterY = 916.0;

  static const double engineHoodMasterX = 1568.0;
  static const double engineHoodMasterY = 927.0;

  static const double mudguardsMasterX = 440.0;
  static const double mudguardsMasterY = 1260.0;

  static const double driverCabinMasterX = 2037.0;
  static const double driverCabinMasterY = 924.0;

  static const List<({double cx, double cy})> wheelCentersMaster = [
    (cx: 577.5, cy: 1322.0), // Axle 1
    (cx: 832.5, cy: 1322.0), // Axle 2
    (cx: 1283.5, cy: 1322.0), // Axle 3
    (cx: 1539.5, cy: 1322.0), // Axle 4
    (cx: 1948.5, cy: 1322.0), // Axle 5
  ];

  // ---------------------------------------------------------------------------
  // Outrigger Stations (Rear: horizontal slide + vertical drop; Mid-front: FIXED housing + vertical drop ONLY)
  // ---------------------------------------------------------------------------
  static const double rearOutriggerHousingMasterX = 277.0;
  static const double rearOutriggerHousingMasterY = 1091.0;

  static const double rearOutriggerBeamMasterX = 280.0;
  static const double rearOutriggerBeamMasterY = 1164.0;
  static const double rearOutriggerBeamPivotLocalX = 15.0;
  static const double rearOutriggerBeamPivotLocalY = 27.0;

  static const double rearOutriggerLegMasterX = 282.0;
  static const double rearOutriggerLegMasterY = 1136.0;
  static const double rearOutriggerLegPivotLocalX = 30.0;
  static const double rearOutriggerLegPivotLocalY = 12.0;

  static const double rearOutriggerPistonMasterX = 300.0;
  static const double rearOutriggerPistonMasterY = 1198.0;
  static const double rearOutriggerPistonPivotLocalX = 16.0;
  static const double rearOutriggerPistonPivotLocalY = 96.0;

  static const double rearOutriggerFootpadMasterX = 268.0;
  static const double rearOutriggerFootpadMasterY = 1334.0;
  static const double rearOutriggerFootpadPivotLocalX = 52.0;
  static const double rearOutriggerFootpadPivotLocalY = 10.0;

  static const double midOutriggerHousingMasterX = 1716.0;
  static const double midOutriggerHousingMasterY = 1146.0;
  static const double midOutriggerHousingPivotLocalX = 32.0;
  static const double midOutriggerHousingPivotLocalY = 12.0;

  static const double midOutriggerPistonMasterX = 1736.0;
  static const double midOutriggerPistonMasterY = 1198.0;
  static const double midOutriggerPistonPivotLocalX = 14.5;
  static const double midOutriggerPistonPivotLocalY = 96.0;

  static const double midOutriggerFootpadMasterX = 1703.0;
  static const double midOutriggerFootpadMasterY = 1333.0;
  static const double midOutriggerFootpadPivotLocalX = 52.0;
  static const double midOutriggerFootpadPivotLocalY = 10.0;

  static const double rearOutriggerBeamSlideMasterPx = -52.0;
  static const double rearOutriggerLegDropMasterPx = 68.0;
  static const double midOutriggerLegDropMasterPx = 68.0;
  static const double farSideOutriggerOffsetX = -14.0;
  static const double farSideOutriggerOffsetY = -4.0;

  // ---------------------------------------------------------------------------
  // Upper Rotating Superstructure & Slewing Ring
  // ---------------------------------------------------------------------------
  static const double slewingPlatformMasterX = 710.0;
  static const double slewingPlatformMasterY = 1039.0;
  static const double slewingPivotMasterX = 895.0; // 710 + 185
  static const double slewingPivotMasterY = 1059.0; // 1039 + 20

  static const double counterweightMasterX = 157.0;
  static const double counterweightMasterY = 793.0;

  static const double rotatingSuperstructureMasterX = 227.0;
  static const double rotatingSuperstructureMasterY = 698.0;

  static const double rearRopeGuideBracketMasterX = 331.0;
  static const double rearRopeGuideBracketMasterY = 763.0;

  static const double rearRopeGuidePulleyMasterX = 328.0;
  static const double rearRopeGuidePulleyMasterY = 722.0;
  static const double rearRopeGuidePulleyCenterX = 394.0; // 328 + 66
  static const double rearRopeGuidePulleyCenterY = 788.0; // 722 + 66

  static const double winchPlatformMasterX = 518.0;
  static const double winchPlatformMasterY = 862.0;

  static const double winchDrumMasterX = 535.0;
  static const double winchDrumMasterY = 818.0;
  static const double winchDrumCenterMasterX = 612.5; // 535 + 77.5
  static const double winchDrumCenterMasterY = 844.5; // 818 + 26.5

  /// Split 2-layer Upper Operator Cabin (frame + translucent glass; zero baked cylinder).
  static const double upperCabinMasterX = 928.0;
  static const double upperCabinMasterY = 739.0;

  static const double handrailMasterX = 997.0;
  static const double handrailMasterY = 769.0;

  static const double slewMaxVisualShiftMasterPx = 18.0;

  // ---------------------------------------------------------------------------
  // Articulated Telescopic Boom (origin at boom heel pivot [520.0, 764.0])
  // ---------------------------------------------------------------------------
  static const double boomPivotMasterX = 520.0;
  static const double boomPivotMasterY = 764.0;
  static const double boomMinAngleRad = 9.5 * math.pi / 180.0;
  static const double boomReferenceAngleRad = 17.2393 * math.pi / 180.0;
  static const double boomMaxAngleRad = 50.0 * math.pi / 180.0;

  static const double boomBasePivotLocalX = 41.0;
  static const double boomBasePivotLocalY = 65.0;

  static const double boomSec1OffsetX = 1043.0;
  static const double boomSec1OffsetY = -70.0;
  static const double boomSec1ScaleY = 1.16;

  static const double boomSec2OffsetX = 1237.0;
  static const double boomSec2OffsetY = -77.0;
  static const double boomSec2ScaleY = 1.24;

  static const double boomSec3OffsetX = 1383.0;
  static const double boomSec3OffsetY = -83.0;
  static const double boomSec3ScaleY = 1.32;

  static const double boomHeadOffsetX = 1819.0;
  static const double boomHeadOffsetY = -56.0;

  static const double boomTopPulleyOffsetX = 1829.0;
  static const double boomTopPulleyOffsetY = -49.0;
  static const double boomTopPulleyRadiusPx = 48.0;

  static const double boomLowerPulleyOffsetX = 1832.5;
  static const double boomLowerPulleyOffsetY = 138.5;
  static const double boomLowerPulleyRadiusPx = 47.0;

  /// Balanced telescopic extension strokes in reference px (total = 495 px, >= 190 px overlap).
  static const double sec1MaxStrokeMasterPx = 180.0;
  static const double sec2MaxStrokeMasterPx = 165.0;
  static const double sec3MaxStrokeMasterPx = 150.0;
  static const double luffingPistonThicknessScale = 1.85;
  static const double totalMaxStrokeMasterPx =
      sec1MaxStrokeMasterPx + sec2MaxStrokeMasterPx + sec3MaxStrokeMasterPx;

  // ---------------------------------------------------------------------------
  // Luffing Hydraulic Cylinder & Piston (Layer 7 behind cab frame/glass)
  // ---------------------------------------------------------------------------
  static const double luffingBasePinMasterX = 1014.5;
  static const double luffingBasePinMasterY = 929.85;
  static const double luffingBarrelPivotLocalX = 15.0;
  static const double luffingBarrelPivotLocalY = 24.0;

  /// World offset of boom lug from boom heel pivot at baseline angle (17.2393 deg):
  /// [1461.5, 654.5] - [520.0, 764.0] = [941.5, -109.5].
  /// In boom-local horizontal (0 deg) coordinates:
  static const double boomLugLocalX = 931.66;
  static const double boomLugLocalY = 174.45;

  static const double luffingPistonPivotLocalX = 460.0;
  static const double luffingPistonPivotLocalY = 18.0;
  static const double clevisPivotLocalX = 30.0;
  static const double clevisPivotLocalY = 33.0;

  // ---------------------------------------------------------------------------
  // Cable Route & Hook Block / Lifting Hook
  // ---------------------------------------------------------------------------
  static const double cableAttachLocalX = 1916.0;
  static const double cableAttachLocalY = -58.0;

  static const double hookBlockPivotLocalX = 55.0;
  static const double hookBlockPivotLocalY = 12.0;
  static const double liftingHookPivotLocalX = 28.0;
  static const double liftingHookPivotLocalY = 8.0;

  /// Converts a reference canvas point `(x, y)` into world-scaled coordinates
  /// relative to the crane's bottom-center anchor `(masterOriginX, masterGroundY)`.
  static Vector2 masterPoint(double x, double y) => Vector2(
        (x - masterOriginX) * worldScale,
        (y - masterGroundY) * worldScale,
      );

  /// Converts a reference delta `(dx, dy)` into world-scaled coordinates.
  static Vector2 masterDelta(double dx, double dy) =>
      Vector2(dx * worldScale, dy * worldScale);

  /// Returns the uniform world-scaled dimensions of a V6.1.1 component sprite.
  static Vector2 scaledSize(Sprite sprite) => Vector2(
        sprite.srcSize.x * worldScale,
        sprite.srcSize.y * worldScale,
      );

  /// Computes the world-scaled boom lug position in upper-structure local space
  /// for a given [pitchRad] (CCW positive) and [slewShiftMasterPx].
  static Vector2 boomLugInUpperLocal(
    double pitchRad, {
    double slewShiftMasterPx = 0.0,
  }) {
    final rot = -pitchRad;
    final cosA = math.cos(rot);
    final sinA = math.sin(rot);
    final wx = boomPivotMasterX +
        slewShiftMasterPx +
        boomLugLocalX * cosA -
        boomLugLocalY * sinA;
    final wy = boomPivotMasterY + boomLugLocalX * sinA + boomLugLocalY * cosA;
    return masterPoint(wx, wy);
  }

  /// Computes the boom-head lower sheave pivot in upper-structure local space.
  static Vector2 boomHeadLowerSheaveInUpperLocal({
    required double pitchRad,
    required double extensionRatio,
    double slewShiftMasterPx = 0.0,
  }) {
    final totalExt = extensionRatio.clamp(0.0, 1.0) * totalMaxStrokeMasterPx;
    final lx =
        boomLowerPulleyOffsetX + boomLowerPulleyRadiusPx + totalExt;
    final ly = boomLowerPulleyOffsetY + boomLowerPulleyRadiusPx;
    final rot = -pitchRad;
    final cosA = math.cos(rot);
    final sinA = math.sin(rot);
    return masterPoint(
      boomPivotMasterX + slewShiftMasterPx + lx * cosA - ly * sinA,
      boomPivotMasterY + lx * sinA + ly * cosA,
    );
  }

  /// Computes the boom-head top sheave pivot in upper-structure local space.
  static Vector2 boomHeadTopSheaveInUpperLocal({
    required double pitchRad,
    required double extensionRatio,
    double slewShiftMasterPx = 0.0,
  }) {
    final totalExt = extensionRatio.clamp(0.0, 1.0) * totalMaxStrokeMasterPx;
    final lx = boomTopPulleyOffsetX + boomTopPulleyRadiusPx + totalExt;
    final ly = boomTopPulleyOffsetY + boomTopPulleyRadiusPx;
    final rot = -pitchRad;
    final cosA = math.cos(rot);
    final sinA = math.sin(rot);
    return masterPoint(
      boomPivotMasterX + slewShiftMasterPx + lx * cosA - ly * sinA,
      boomPivotMasterY + lx * sinA + ly * cosA,
    );
  }
}
