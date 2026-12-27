import 'package:flame/components.dart';

class CementMixerV2PartPlacement {
  const CementMixerV2PartPlacement({
    required this.componentId,
    required this.renderOrder,
    required this.worldX,
    required this.worldY,
    required this.pivotLocalX,
    required this.pivotLocalY,
  });

  final String componentId;
  final int renderOrder;
  final double worldX;
  final double worldY;
  final double pivotLocalX;
  final double pivotLocalY;
}

/// Geometry & pivot specification for Cement Mixer Truck V2 (`1344 x 756` master).
class CementMixerV2GeometrySpec {
  const CementMixerV2GeometrySpec._();

  static const double worldScale = 0.34;
  static const double masterOriginX = 660.0;
  static const double masterGroundY = 675.0;

  static const double componentWidth = 416.0;
  static const double componentHeight = 200.0;

  static const double wheelRadiusWorldPx = 86.0 * worldScale;

  // Measured drum roller-track & support roller contact radii (master px)
  static const double rearDrumTrackRadiusMasterPx = 170.0;
  static const double rearRollerRadiusMasterPx = 22.0;
  static const double rearRollerGearRatio =
      rearDrumTrackRadiusMasterPx / rearRollerRadiusMasterPx;

  static const double frontDrumTrackRadiusMasterPx = 122.0;
  static const double frontRollerRadiusMasterPx = 20.0;
  static const double frontRollerGearRatio =
      frontDrumTrackRadiusMasterPx / frontRollerRadiusMasterPx;

  // Chute & hydraulic pivots (master px)
  static const double chutePivotMasterX = 198.0;
  static const double chutePivotMasterY = 327.0;
  static const double chuteExtHingeMasterX = 140.0;
  static const double chuteExtHingeMasterY = 369.0;
  static const double chuteHydBasePinMasterX = 210.0;
  static const double chuteHydBasePinMasterY = 456.0;
  static const double chuteHydRodPinMasterX = 140.0;
  static const double chuteHydRodPinMasterY = 419.0;

  static Vector2 masterPoint(double x, double y) => Vector2(
        (x - masterOriginX) * worldScale,
        (y - masterGroundY) * worldScale,
      );

  static Vector2 scaledSize(Sprite sprite) => Vector2(
        sprite.srcSize.x * worldScale,
        sprite.srcSize.y * worldScale,
      );

  static const List<CementMixerV2PartPlacement> allPlacements = [
    CementMixerV2PartPlacement(componentId: 'cmx_v2_chassis_body', renderOrder: 1, worldX: 129, worldY: 98, pivotLocalX: 569.5, pivotLocalY: 288.5),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_wheel_rear', renderOrder: 14, worldX: 257, worldY: 503, pivotLocalX: 86.0, pivotLocalY: 86.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_wheel_mid', renderOrder: 15, worldX: 458, worldY: 505, pivotLocalX: 86.0, pivotLocalY: 86.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_wheel_front', renderOrder: 16, worldX: 959, worldY: 503, pivotLocalX: 86.0, pivotLocalY: 86.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_drum_master', renderOrder: 18, worldX: 220, worldY: 108, pivotLocalX: 283.0, pivotLocalY: 179.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_rear_support_roller', renderOrder: 21, worldX: 355, worldY: 412, pivotLocalX: 30.8, pivotLocalY: 24.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_front_support_roller', renderOrder: 21, worldX: 668, worldY: 434, pivotLocalX: 28.0, pivotLocalY: 22.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_chute_hyd_barrel', renderOrder: 24, worldX: 152, worldY: 412, pivotLocalX: 58.0, pivotLocalY: 44.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_chute_hyd_piston', renderOrder: 25, worldX: 128, worldY: 405, pivotLocalX: 12.0, pivotLocalY: 14.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_chute_main', renderOrder: 26, worldX: 78, worldY: 305, pivotLocalX: 120.0, pivotLocalY: 22.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_chute_extension', renderOrder: 27, worldX: 52, worldY: 345, pivotLocalX: 88.0, pivotLocalY: 24.0),
    CementMixerV2PartPlacement(componentId: 'cmx_v2_cabin', renderOrder: 30, worldX: 942, worldY: 170, pivotLocalX: 163.0, pivotLocalY: 175.0),
  ];
}
