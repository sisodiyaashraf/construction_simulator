import 'dart:math' as math;

import 'package:flame/components.dart';

/// Calibrated Mobile Crane V5 geometry & manifest layout constants derived
/// directly from `assets/images/vehicles/mobile_crane_v5/manifests/v5_assembly_and_cable_manifest.json`
/// and `metadata/v5_reference_specification.json` (`2688x1512` orthographic
/// right-facing elevation, `ground_baseline_y = 1435.0`).
class MobileCraneV5GeometrySpec {
  const MobileCraneV5GeometrySpec._();

  /// Reference canvas dimensions (px).
  static const double referenceWidthPx = 2688.0;
  static const double referenceHeightPx = 1512.0;

  /// Average V5 wheel diameter in reference px (5 axles: 253.52..248.76).
  static const double wheelMasterDiameterPx = 252.134;

  /// World-calibrated tyre diameter (matches `VehicleScaleConfig.mobileCrane`).
  static const double wheelWorldDiameterPx = 51.52;

  /// Uniform reference-to-world scale (`51.52 / 252.134`).
  static const double worldScale = wheelWorldDiameterPx / wheelMasterDiameterPx;

  /// Horizontal origin in reference px (midpoint between axle 1 and axle 5).
  static const double masterOriginX = 1327.145;

  /// Ground contact baseline Y in reference px.
  static const double masterGroundY = 1435.0;

  // ---------------------------------------------------------------------------
  // Carrier & 5 Wheel Axles (world_placement_xy + pivot_local_xy)
  // ---------------------------------------------------------------------------
  static const double chassisMasterX = 185.0;
  static const double chassisMasterY = 1059.0;

  static const double storagePanelsMasterX = 230.0;
  static const double storagePanelsMasterY = 1133.0;

  static const double ladderMasterX = 368.0;
  static const double ladderMasterY = 1067.0;

  static const double fuelTankMasterX = 1025.0;
  static const double fuelTankMasterY = 1205.0;

  static const double exhaustMasterX = 1688.0;
  static const double exhaustMasterY = 882.0;

  static const double engineHoodMasterX = 1647.0;
  static const double engineHoodMasterY = 899.0;

  static const double mudguardsMasterX = 453.0;
  static const double mudguardsMasterY = 1250.0;

  static const double driverCabinMasterX = 2133.0;
  static const double driverCabinMasterY = 893.0;

  static const List<({double cx, double cy})> wheelCentersMaster = [
    (cx: 609.0, cy: 1306.0), // Axle 1: 476 + 133, 1173 + 133
    (cx: 873.0, cy: 1306.0), // Axle 2: 740 + 133, 1173 + 133
    (cx: 1350.0, cy: 1306.0), // Axle 3: 1217 + 133, 1173 + 133
    (cx: 1614.0, cy: 1306.0), // Axle 4: 1481 + 133, 1173 + 133
    (cx: 2046.0, cy: 1306.0), // Axle 5: 1913 + 133, 1173 + 133
  ];

  // ---------------------------------------------------------------------------
  // Outrigger Stations (4 Assemblies: near/far rear + near/far mid-front)
  // ---------------------------------------------------------------------------
  static const double rearOutriggerHousingMasterX = 285.0;
  static const double rearOutriggerHousingMasterY = 1075.0;
  static const double rearOutriggerBeamPivotWorldX = 410.0; // 215 + 195
  static const double rearOutriggerBeamPivotWorldY = 1166.0; // 1126 + 40
  static const double rearOutriggerLegPivotWorldX = 327.0; // 296 + 31
  static const double rearOutriggerLegPivotWorldY = 1123.0; // 1113 + 10
  static const double rearOutriggerFootpadLocalDx = 0.0;
  static const double rearOutriggerFootpadLocalDy = 216.0; // 1339 - 1123

  static const double frontOutriggerLegMasterX = 1803.0;
  static const double frontOutriggerLegMasterY = 1124.0;
  static const double frontOutriggerLegPivotWorldX = 1834.0; // 1803 + 31
  static const double frontOutriggerLegPivotWorldY = 1134.0; // 1124 + 10
  static const double frontOutriggerFootpadLocalDy = 196.0; // 1330 - 1134

  static const double rearOutriggerBeamSlideMasterPx = -78.0;
  static const double frontOutriggerBeamSlideMasterPx = 56.0;
  static const double rearOutriggerLegDropMasterPx = 58.0;
  static const double frontOutriggerLegDropMasterPx = 67.0;
  static const double farSideOutriggerOffsetX = -16.0;
  static const double farSideOutriggerOffsetY = -4.0;

  // ---------------------------------------------------------------------------
  // Upper Rotating Superstructure & Slewing Ring
  // ---------------------------------------------------------------------------
  static const double slewingPivotMasterX = 930.0; // 740 + 190
  static const double slewingPivotMasterY = 1043.0; // 1023 + 20
  static const double slewingPlatformMasterX = 740.0;
  static const double slewingPlatformMasterY = 1023.0;

  static const double counterweightTrayMasterX = 155.0;
  static const double counterweightTrayMasterY = 951.0;

  static const double counterweightMasterX = 164.0;
  static const double counterweightMasterY = 791.0;

  static const double rotatingSuperstructureMasterX = 240.0;
  static const double rotatingSuperstructureMasterY = 655.0;

  static const double winchPlatformMasterX = 509.0;
  static const double winchPlatformMasterY = 834.0;

  static const double winchDrumCenterMasterX = 603.0; // 521 + 82
  static const double winchDrumCenterMasterY = 812.0; // 789 + 23

  static const double upperCabinMasterX = 957.0;
  static const double upperCabinMasterY = 698.0;

  static const double handrailMasterX = 513.0;
  static const double handrailMasterY = 711.0;

  static const double slewMaxVisualShiftMasterPx = 18.0;

  // ---------------------------------------------------------------------------
  // Articulated Telescopic Boom (origin at boom heel pivot [548.0, 741.9])
  // ---------------------------------------------------------------------------
  static const double boomPivotMasterX = 548.0;
  static const double boomPivotMasterY = 741.9;
  static const double boomReferenceAngleRad = 17.2936 * math.pi / 180.0;

  static const double boomBasePivotLocalX = 70.0;
  static const double boomBasePivotLocalY = 85.0;

  static const double boomSec1OffsetX = 1377.0;
  static const double boomSec1OffsetY = -80.0;

  static const double boomSec2OffsetX = 1569.0;
  static const double boomSec2OffsetY = -75.0;

  static const double boomSec3OffsetX = 1711.0;
  static const double boomSec3OffsetY = -72.0;

  static const double boomHeadOffsetX = 1911.0;
  static const double boomHeadOffsetY = -77.0;

  static const double boomTopPulleyOffsetX = 1918.0;
  static const double boomTopPulleyOffsetY = -78.0;

  static const double boomBottomPulleyOffsetX = 1910.0;
  static const double boomBottomPulleyOffsetY = 135.0;

  /// Per-section telescopic extension strokes in reference px (total = 570 px).
  static const double sec1MaxStrokeMasterPx = 220.0;
  static const double sec2MaxStrokeMasterPx = 190.0;
  static const double sec3MaxStrokeMasterPx = 160.0;
  static const double totalMaxStrokeMasterPx =
      sec1MaxStrokeMasterPx + sec2MaxStrokeMasterPx + sec3MaxStrokeMasterPx;

  // ---------------------------------------------------------------------------
  // Luffing Hydraulic Cylinder & Piston
  // ---------------------------------------------------------------------------
  /// Boom-local lug offset computed by derotating [1525, 618] around [548, 741.9] by +17.2936 deg.
  static const double luffingLugBoomLocalX = 969.66;
  static const double luffingLugBoomLocalY = 172.13;

  /// Turret-local cylinder base clevis computed along -32.8676 deg from gland [1425.89, 682.04].
  static const double luffingBasePinMasterX = 1215.1;
  static const double luffingBasePinMasterY = 818.3;

  static const double luffingBarrelBaseLocalX = 14.0;
  static const double luffingBarrelBaseLocalY = 42.0;

  static const double luffingPistonTipLocalX = 236.0;
  static const double luffingPistonTipLocalY = 24.0;

  // ---------------------------------------------------------------------------
  // Wire Rope Route & Hook Block
  // ---------------------------------------------------------------------------
  static const double turretRopeExitMasterX = 362.0;
  static const double turretRopeExitMasterY = 694.0;

  /// Boom-local guide points derotated from manifest reference segments.
  static const double midBoomGuideLocalX = 950.7;
  static const double midBoomGuideLocalY = -62.1;

  static const double collarGuideLocalX = 1656.0;
  static const double collarGuideLocalY = -69.5;

  /// Boom-head cable anchor points (relative to boom_head origin + stroke).
  static const double headTopSheaveLocalX = 1978.0;
  static const double headTopSheaveLocalY = -45.0;

  static const double headBottomSheaveLeftLocalX = 1938.0;
  static const double headBottomSheaveLeftLocalY = 172.0;

  static const double headBottomSheaveRightLocalX = 1972.0;
  static const double headBottomSheaveRightLocalY = 172.0;

  static const double cableAttachOffsetFromHeadX = 1972.0;
  static const double cableAttachOffsetFromHeadY = -20.0;

  static const double hookBlockPivotLocalX = 58.0;
  static const double hookBlockPivotLocalY = 12.0;
  static const double liftingHookOffsetFromBlockX = 58.0;
  static const double liftingHookOffsetFromBlockY = 157.0;
  static const double liftingHookPivotLocalX = 30.0;
  static const double liftingHookPivotLocalY = 8.0;

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  static Vector2 masterPoint(double mx, double my) => Vector2(
        (mx - masterOriginX) * worldScale,
        (my - masterGroundY) * worldScale,
      );

  static Vector2 masterDelta(double dx, double dy) =>
      Vector2(dx * worldScale, dy * worldScale);

  static Vector2 scaledSize(Sprite sprite, [double mult = 1.0]) => Vector2(
        sprite.srcSize.x * worldScale * mult,
        sprite.srcSize.y * worldScale * mult,
      );
}
