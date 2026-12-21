import 'dart:math' as math;

import 'package:flame/components.dart';

/// Calibrated Telehandler geometry & master-reference layout constants derived
/// directly from the Phase 13.1 `1344x756` orthographic master reference
/// (`ground_baseline_y = 674.0`, right-facing lateral elevation), scaled uniformly
/// by [worldScale] (`72.0 / 234.0`) so tyres maintain an exact `72.0 px`
/// (`frontWheelRadiusPx = 36.0`) diameter matching [VehicleScaleConfig.telehandler].
class TelehandlerGeometrySpec {
  const TelehandlerGeometrySpec._();

  /// Uniform master-to-world scale (`72 px tyre diameter / 234 px master tyre`).
  static const double worldScale = 72.0 / 234.0;

  /// Horizontal center between rear axle (314) and front axle (830) in master px.
  static const double masterOriginX = 572.0;

  /// Master road contact baseline Y coordinate.
  static const double masterGroundY = 674.0;

  // ---------------------------------------------------------------------------
  // Wheels & Axles
  // ---------------------------------------------------------------------------
  static const double wheelSpriteWidthPx = 219.0;
  static const double wheelSpriteHeightPx = 220.0;
  static const double wheelOpaqueDiameterPx = 206.0;
  static const double wheelMasterDiameterPx = 234.0;
  static const double wheelMasterScale =
      wheelMasterDiameterPx / wheelOpaqueDiameterPx; // 1.13592233

  static const double rearAxleMasterX = 314.0;
  static const double frontAxleMasterX = 830.0;
  static const double wheelCenterMasterY = 557.0;

  static const double wheelPivotNormX = 110.5 / wheelSpriteWidthPx;
  static const double wheelPivotNormY = 110.5 / wheelSpriteHeightPx;

  // ---------------------------------------------------------------------------
  // Main Chassis, Counterweight, Cabin & Mudguards
  // ---------------------------------------------------------------------------
  static const double chassisMasterScale = 1.0;
  static const double chassisMasterX = 174.0; // 314.0 - 140.0
  static const double chassisMasterY = 274.0; // 557.0 - 283.0

  static const double counterweightMasterScale = 1.0;
  static const double counterweightMasterX = 79.0;
  static const double counterweightMasterY = 340.0;

  static const double cabinMasterScale = 1.0;
  static const double cabinMasterX = 414.0;
  static const double cabinMasterY = 116.0;

  static const double rearMudguardMasterScale = 1.0;
  static const double rearMudguardMasterX = 183.0;
  static const double rearMudguardMasterY = 400.0;

  static const double frontMudguardMasterScale = 1.0;
  static const double frontMudguardMasterX = 707.0;
  static const double frontMudguardMasterY = 408.0;

  // ---------------------------------------------------------------------------
  // Outrigger & Exterior Details
  // ---------------------------------------------------------------------------
  static const double outriggerMasterScale = 1.0;
  static const double outriggerRestMasterX = 942.0;
  static const double outriggerRestMasterY = 465.0;
  static const double outriggerDeployDropMasterPx = 86.0;

  static const double exhaustMasterScale = 1.0;
  static const double exhaustMasterX = 362.0;
  static const double exhaustMasterY = 189.0;

  static const double headlightsMasterScale = 0.5;
  static const double headlightsAttachMasterX = 934.0;
  static const double headlightsAttachMasterY = 468.0;
  static const double headlightsPivotNormX = 40.0 / 100.0;
  static const double headlightsPivotNormY = 134.0 / 148.0;

  static const double rearLightsMasterScale = 0.5;
  static const double rearLightsAttachMasterX = 132.0;
  static const double rearLightsAttachMasterY = 429.0;
  static const double rearLightsPivotNormX = 40.0 / 80.0;
  static const double rearLightsPivotNormY = 78.0 / 156.0;

  static const double roofBeaconMasterScale = 0.5;
  static const double roofBeaconAttachMasterX = 501.0;
  static const double roofBeaconAttachMasterY = 132.0;
  static const double roofBeaconPivotNormX = 42.5 / 85.0;
  static const double roofBeaconPivotNormY = 76.0 / 88.0;

  // ---------------------------------------------------------------------------
  // Articulated Boom Assembly & Lift Hydraulics
  // ---------------------------------------------------------------------------
  static const double turretPivotMasterX = 206.0;
  static const double turretPivotMasterY = 307.0;

  /// Rest boom slope (+2.1 deg clockwise in master coordinates).
  static const double restBoomAngleRad = 2.1 * math.pi / 180.0;

  static const double boomBaseSpriteW = 681.0;
  static const double boomBaseSpriteH = 114.0;
  static const double boomBasePivotPxX = 46.0;
  static const double boomBasePivotPxY = 54.3;
  static const double boomBasePivotNormX = boomBasePivotPxX / boomBaseSpriteW;
  static const double boomBasePivotNormY = boomBasePivotPxY / boomBaseSpriteH;

  static const double boomInnerSpriteW = 670.0;
  static const double boomInnerSpriteH = 78.0;
  static const double boomInnerRightMountPxX = 661.0;
  static const double boomInnerRightMountPxY = 39.0;
  static const double boomInnerPivotNormX =
      boomInnerRightMountPxX / boomInnerSpriteW;
  static const double boomInnerPivotNormY =
      boomInnerRightMountPxY / boomInnerSpriteH;

  /// Distance along boom local +X from turret pivot (46, 54.3) to inner boom right flange at rest.
  static const double innerBoomRestDxMaster = 727.5;
  static const double innerBoomRestDyMaster = 4.3;

  /// Maximum unstretched telescopic translation along outer boom axis (master px).
  static const double maxBoomStrokeMasterPx = 260.0;

  static const double boomHeadSpriteW = 144.0;
  static const double boomHeadSpriteH = 246.0;
  static const double boomHeadPivotPxX = 8.0;
  static const double boomHeadPivotPxY = 42.0;
  static const double boomHeadPivotNormX = boomHeadPivotPxX / boomHeadSpriteW;
  static const double boomHeadPivotNormY = boomHeadPivotPxY / boomHeadSpriteH;

  static const double carriageHingeDeltaFromHeadPivotMasterX = 122.0 - 8.0;
  static const double carriageHingeDeltaFromHeadPivotMasterY = 180.0 - 42.0;

  static const double forkCarriageSpriteW = 100.0;
  static const double forkCarriageSpriteH = 131.0;
  static const double forkCarriagePivotPxX = 41.0;
  static const double forkCarriagePivotPxY = 45.0;
  static const double forkCarriagePivotNormX =
      forkCarriagePivotPxX / forkCarriageSpriteW;
  static const double forkCarriagePivotNormY =
      forkCarriagePivotPxY / forkCarriageSpriteH;

  static const double forkMountInCarriageMasterX = 90.0;
  static const double forkMountInCarriageMasterY = 33.0;
  static const double forkMountDeltaFromCarriagePivotMasterX =
      forkMountInCarriageMasterX - forkCarriagePivotPxX;
  static const double forkMountDeltaFromCarriagePivotMasterY =
      forkMountInCarriageMasterY - forkCarriagePivotPxY;

  static const double forkPairSpriteW = 224.0;
  static const double forkPairSpriteH = 141.0;
  static const double forkPairPivotPxX = 22.0;
  static const double forkPairPivotPxY = 22.0;
  static const double forkPairPivotNormX = forkPairPivotPxX / forkPairSpriteW;
  static const double forkPairPivotNormY = forkPairPivotPxY / forkPairSpriteH;

  /// Fork tine tip offset in master px relative to fork pair mounting shank `(22, 22)`.
  static const double forkTipDeltaFromForkMountMasterX = 216.0 - 22.0;
  static const double forkTipDeltaFromForkMountMasterY = 120.0 - 22.0;

  /// Hydraulic lift cylinder lower pin on chassis `(94, 112)` -> master `(268, 386)`.
  static const double hydLowerPinMasterX = 268.0;
  static const double hydLowerPinMasterY = 386.0;

  /// Boom clevis offset relative to boom turret pivot `(282.3 - 46.0, 92.2 - 54.3)`.
  static const double hydBoomClevisDeltaMasterX = 282.3 - boomBasePivotPxX;
  static const double hydBoomClevisDeltaMasterY = 92.2 - boomBasePivotPxY;

  static const double hydCylinderSpriteW = 232.0;
  static const double hydCylinderSpriteH = 59.0;
  static const double hydCylinderPivotNormX = 16.5 / hydCylinderSpriteW;
  static const double hydCylinderPivotNormY = 34.5 / hydCylinderSpriteH;

  static const double hydPistonSpriteW = 174.0;
  static const double hydPistonSpriteH = 43.0;
  static const double hydPistonPivotNormX = 156.0 / hydPistonSpriteW;
  static const double hydPistonPivotNormY = 22.0 / hydPistonSpriteH;

  // ---------------------------------------------------------------------------
  // Coordinate Conversion Helpers
  // ---------------------------------------------------------------------------
  /// Converts a point in `1344x756` master space into [TelehandlerAssemblyRoot]
  /// local coordinates where `(0, 0)` sits at the road contact centerline.
  static Vector2 masterPoint(double mx, double my) => Vector2(
        (mx - masterOriginX) * worldScale,
        (my - masterGroundY) * worldScale,
      );

  /// Converts a design-space vector delta into world-scaled local units.
  static Vector2 masterDelta(double dx, double dy) =>
      Vector2(dx * worldScale, dy * worldScale);

  /// Computes uniformly scaled Flame sprite dimensions preserving aspect ratio.
  static Vector2 scaledSize(Sprite sprite, double masterScale) => Vector2(
        sprite.srcSize.x * masterScale * worldScale,
        sprite.srcSize.y * masterScale * worldScale,
      );

  /// Computes boom clevis coordinates inside [TelehandlerAssemblyRoot] local space.
  static Vector2 computeBoomClevisLocal(double boomPitchRad) {
    final boomAngle = restBoomAngleRad - boomPitchRad;
    final cosA = math.cos(boomAngle);
    final sinA = math.sin(boomAngle);
    final turret = masterPoint(turretPivotMasterX, turretPivotMasterY);
    final rel = masterDelta(
      hydBoomClevisDeltaMasterX,
      hydBoomClevisDeltaMasterY,
    );
    return Vector2(
      turret.x + rel.x * cosA - rel.y * sinA,
      turret.y + rel.x * sinA + rel.y * cosA,
    );
  }

  /// Computes fork tine tip coordinates in [TelehandlerAssemblyRoot] local space.
  static Vector2 computeForkTipLocal({
    required double boomPitchRad,
    required double boomExtensionRatio,
    required double forkTiltRad,
  }) {
    final boomAngle = restBoomAngleRad - boomPitchRad;
    final cosB = math.cos(boomAngle);
    final sinB = math.sin(boomAngle);
    final extMaster =
        boomExtensionRatio.clamp(0.0, 1.0) * maxBoomStrokeMasterPx;

    final turret = masterPoint(turretPivotMasterX, turretPivotMasterY);
    final carriageRelBoom = masterDelta(
      innerBoomRestDxMaster +
          extMaster +
          carriageHingeDeltaFromHeadPivotMasterX,
      innerBoomRestDyMaster + carriageHingeDeltaFromHeadPivotMasterY,
    );
    final carriageHinge = Vector2(
      turret.x + carriageRelBoom.x * cosB - carriageRelBoom.y * sinB,
      turret.y + carriageRelBoom.x * sinB + carriageRelBoom.y * cosB,
    );

    final forkWorldAngle = -forkTiltRad;
    final cosF = math.cos(forkWorldAngle);
    final sinF = math.sin(forkWorldAngle);
    final tipRelCarriage = masterDelta(
      forkMountDeltaFromCarriagePivotMasterX +
          forkTipDeltaFromForkMountMasterX,
      forkMountDeltaFromCarriagePivotMasterY +
          forkTipDeltaFromForkMountMasterY,
    );
    return Vector2(
      carriageHinge.x + tipRelCarriage.x * cosF - tipRelCarriage.y * sinF,
      carriageHinge.y + tipRelCarriage.x * sinF + tipRelCarriage.y * cosF,
    );
  }
}
