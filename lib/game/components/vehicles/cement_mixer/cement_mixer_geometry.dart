import 'package:flame/components.dart';

/// Placement metadata for one modular Cement Mixer Truck V1.2 component
/// directly from `cement_mixer_component_manifest.json` (2720x1530 master).
class CementMixerPartPlacement {
  const CementMixerPartPlacement({
    required this.componentId,
    required this.parentId,
    required this.renderOrder,
    required this.worldX,
    required this.worldY,
    required this.pivotLocalX,
    required this.pivotLocalY,
    required this.width,
    required this.height,
  });

  final String componentId;
  final String? parentId;
  final int renderOrder;
  final double worldX;
  final double worldY;
  final double pivotLocalX;
  final double pivotLocalY;
  final double width;
  final double height;
}

/// Calibrated geometry & pivot specification for Cement Mixer Truck V1.2.
///
/// Reference canvas: `2720 x 1530`, vehicle faces RIGHT, wheel centers at
/// `y = 1133` with `289 px` circular diameter (`groundY = 1277.5`).
class CementMixerGeometrySpec {
  const CementMixerGeometrySpec._();

  static const double worldScale = 0.172;
  static const double masterWidth = 2720.0;
  static const double masterHeight = 1530.0;
  static const double masterOriginX = 1402.5;
  static const double masterGroundY = 1277.5;

  static const double componentWidth = 416.0;
  static const double componentHeight = 200.0;

  static const List<({double cx, double cy})> wheelCentersMaster = [
    (cx: 677.0, cy: 1133.0),
    (cx: 1010.0, cy: 1133.0),
    (cx: 1646.0, cy: 1133.0),
    (cx: 2128.0, cy: 1133.0),
  ];

  static const double wheelDiameterWorldPx = 289.0 * worldScale;
  static const double wheelRadiusWorldPx = wheelDiameterWorldPx * 0.5;
  static const double wheelPivotLocalXY = 148.0;

  // Measured drum roller-track & support roller contact radii (master px)
  static const double rearRollerMasterX = 684.0;
  static const double rearRollerMasterY = 688.0;
  static const double rearDrumTrackRadiusMasterPx = 198.0;
  static const double rearRollerRadiusMasterPx = 27.0;
  static const double rearRollerGearRatio =
      rearDrumTrackRadiusMasterPx / rearRollerRadiusMasterPx;

  static const double frontRollerMasterX = 1538.0;
  static const double frontRollerMasterY = 772.0;
  static const double frontDrumTrackRadiusMasterPx = 134.0;
  static const double frontRollerRadiusMasterPx = 25.0;
  static const double frontRollerGearRatio =
      frontDrumTrackRadiusMasterPx / frontRollerRadiusMasterPx;

  // Chute & hydraulic pivots from cement_mixer_connections_and_pivots.json
  static const double chutePivotMasterX = 435.0;
  static const double chutePivotMasterY = 705.0;
  static const double chuteExtHingeMasterX = 254.0;
  static const double chuteExtHingeMasterY = 807.0;
  static const double chuteHydBasePinMasterX = 418.0;
  static const double chuteHydBasePinMasterY = 910.0;
  static const double chuteHydRodPinMasterX = 318.0;
  static const double chuteHydRodPinMasterY = 859.0;

  static Vector2 masterPoint(double x, double y) => Vector2(
        (x - masterOriginX) * worldScale,
        (y - masterGroundY) * worldScale,
      );

  static Vector2 scaledSize(Sprite sprite) => Vector2(
        sprite.srcSize.x * worldScale,
        sprite.srcSize.y * worldScale,
      );

  /// Exact 39-component placement table ordered by `render_order` (`1..39`).
  static const List<CementMixerPartPlacement> allPlacements = [
    CementMixerPartPlacement(
        componentId: 'cmx_chassis_frame',
        parentId: null,
        renderOrder: 1,
        worldX: 416,
        worldY: 908,
        pivotLocalX: 1037.0,
        pivotLocalY: 189.0,
        width: 2074,
        height: 378),
    CementMixerPartPlacement(
        componentId: 'cmx_suspension_tandem',
        parentId: 'cmx_chassis_frame',
        renderOrder: 2,
        worldX: 788,
        worldY: 1008,
        pivotLocalX: 57.5,
        pivotLocalY: 90.5,
        width: 115,
        height: 181),
    CementMixerPartPlacement(
        componentId: 'cmx_rear_bumper',
        parentId: 'cmx_chassis_frame',
        renderOrder: 3,
        worldX: 369,
        worldY: 968,
        pivotLocalX: 66.0,
        pivotLocalY: 81.5,
        width: 132,
        height: 163),
    CementMixerPartPlacement(
        componentId: 'cmx_rear_lights',
        parentId: 'cmx_chassis_frame',
        renderOrder: 4,
        worldX: 442,
        worldY: 912,
        pivotLocalX: 25.5,
        pivotLocalY: 16.5,
        width: 51,
        height: 33),
    CementMixerPartPlacement(
        componentId: 'cmx_fuel_tank',
        parentId: 'cmx_chassis_frame',
        renderOrder: 5,
        worldX: 1180,
        worldY: 952,
        pivotLocalX: 155.5,
        pivotLocalY: 84.5,
        width: 311,
        height: 169),
    CementMixerPartPlacement(
        componentId: 'cmx_air_tanks',
        parentId: 'cmx_chassis_frame',
        renderOrder: 6,
        worldX: 720,
        worldY: 818,
        pivotLocalX: 114.5,
        pivotLocalY: 54.5,
        width: 229,
        height: 109),
    CementMixerPartPlacement(
        componentId: 'cmx_battery_toolbox',
        parentId: 'cmx_chassis_frame',
        renderOrder: 7,
        worldX: 1804,
        worldY: 954,
        pivotLocalX: 75.5,
        pivotLocalY: 91.5,
        width: 151,
        height: 183),
    CementMixerPartPlacement(
        componentId: 'cmx_rear_wheel_arches',
        parentId: 'cmx_chassis_frame',
        renderOrder: 8,
        worldX: 496,
        worldY: 916,
        pivotLocalX: 350.5,
        pivotLocalY: 79.5,
        width: 701,
        height: 159),
    CementMixerPartPlacement(
        componentId: 'cmx_mid_wheel_arch',
        parentId: 'cmx_chassis_frame',
        renderOrder: 9,
        worldX: 1476,
        worldY: 934,
        pivotLocalX: 160.5,
        pivotLocalY: 71.5,
        width: 321,
        height: 143),
    CementMixerPartPlacement(
        componentId: 'cmx_front_wheel_arch',
        parentId: 'cmx_chassis_frame',
        renderOrder: 10,
        worldX: 1938,
        worldY: 888,
        pivotLocalX: 164.5,
        pivotLocalY: 141.0,
        width: 329,
        height: 282),
    CementMixerPartPlacement(
        componentId: 'cmx_front_bumper',
        parentId: 'cmx_chassis_frame',
        renderOrder: 11,
        worldX: 2242,
        worldY: 912,
        pivotLocalX: 124.5,
        pivotLocalY: 88.5,
        width: 249,
        height: 177),
    CementMixerPartPlacement(
        componentId: 'cmx_front_lights',
        parentId: 'cmx_front_bumper',
        renderOrder: 12,
        worldX: 2390,
        worldY: 944,
        pivotLocalX: 50.5,
        pivotLocalY: 42.5,
        width: 101,
        height: 85),
    CementMixerPartPlacement(
        componentId: 'cmx_side_steps',
        parentId: 'cmx_chassis_frame',
        renderOrder: 13,
        worldX: 2248,
        worldY: 952,
        pivotLocalX: 100.5,
        pivotLocalY: 110.5,
        width: 201,
        height: 221),
    CementMixerPartPlacement(
        componentId: 'cmx_wheel_axle_1',
        parentId: 'cmx_chassis_frame',
        renderOrder: 14,
        worldX: 529,
        worldY: 985,
        pivotLocalX: 148.0,
        pivotLocalY: 148.0,
        width: 297,
        height: 297),
    CementMixerPartPlacement(
        componentId: 'cmx_wheel_axle_2',
        parentId: 'cmx_chassis_frame',
        renderOrder: 15,
        worldX: 862,
        worldY: 985,
        pivotLocalX: 148.0,
        pivotLocalY: 148.0,
        width: 297,
        height: 297),
    CementMixerPartPlacement(
        componentId: 'cmx_wheel_axle_3',
        parentId: 'cmx_chassis_frame',
        renderOrder: 16,
        worldX: 1498,
        worldY: 985,
        pivotLocalX: 148.0,
        pivotLocalY: 148.0,
        width: 297,
        height: 297),
    CementMixerPartPlacement(
        componentId: 'cmx_wheel_axle_4',
        parentId: 'cmx_chassis_frame',
        renderOrder: 17,
        worldX: 1980,
        worldY: 985,
        pivotLocalX: 148.0,
        pivotLocalY: 148.0,
        width: 297,
        height: 297),
    CementMixerPartPlacement(
        componentId: 'cmx_mixing_drum',
        parentId: 'cmx_drum_front_support',
        renderOrder: 18,
        worldX: 530,
        worldY: 301,
        pivotLocalX: 525.0,
        pivotLocalY: 294.0,
        width: 1070,
        height: 618),
    CementMixerPartPlacement(
        componentId: 'cmx_drum_front_support',
        parentId: 'cmx_chassis_frame',
        renderOrder: 19,
        worldX: 1506,
        worldY: 644,
        pivotLocalX: 106.0,
        pivotLocalY: 272.0,
        width: 210,
        height: 283),
    CementMixerPartPlacement(
        componentId: 'cmx_drum_drive_motor',
        parentId: 'cmx_drum_front_support',
        renderOrder: 20,
        worldX: 1668,
        worldY: 647,
        pivotLocalX: 88.0,
        pivotLocalY: 140.0,
        width: 176,
        height: 280),
    CementMixerPartPlacement(
        componentId: 'cmx_water_tank',
        parentId: 'cmx_drum_front_support',
        renderOrder: 21,
        worldX: 1616,
        worldY: 460,
        pivotLocalX: 95.5,
        pivotLocalY: 97.5,
        width: 191,
        height: 195),
    CementMixerPartPlacement(
        componentId: 'cmx_drum_rear_support',
        parentId: 'cmx_chassis_frame',
        renderOrder: 22,
        worldX: 548,
        worldY: 575,
        pivotLocalX: 97.0,
        pivotLocalY: 341.0,
        width: 184,
        height: 352),
    CementMixerPartPlacement(
        componentId: 'cmx_exhaust_stack',
        parentId: 'cmx_chassis_frame',
        renderOrder: 23,
        worldX: 1836,
        worldY: 433,
        pivotLocalX: 68.5,
        pivotLocalY: 260.0,
        width: 137,
        height: 520),
    CementMixerPartPlacement(
        componentId: 'cmx_loading_hopper',
        parentId: 'cmx_rear_frame_and_railings',
        renderOrder: 24,
        worldX: 333,
        worldY: 253,
        pivotLocalX: 112.0,
        pivotLocalY: 124.0,
        width: 243,
        height: 208),
    CementMixerPartPlacement(
        componentId: 'cmx_rear_frame_and_railings',
        parentId: 'cmx_chassis_frame',
        renderOrder: 25,
        worldX: 331,
        worldY: 440,
        pivotLocalX: 76.5,
        pivotLocalY: 149.0,
        width: 226,
        height: 483),
    CementMixerPartPlacement(
        componentId: 'cmx_chute_pivot_assembly',
        parentId: 'cmx_rear_frame_and_railings',
        renderOrder: 26,
        worldX: 330,
        worldY: 618,
        pivotLocalX: 95.0,
        pivotLocalY: 70.0,
        width: 151,
        height: 119),
    CementMixerPartPlacement(
        componentId: 'cmx_chute_hydraulic_piston',
        parentId: 'cmx_chute_hydraulic_barrel',
        renderOrder: 27,
        worldX: 311,
        worldY: 847,
        pivotLocalX: 7.0,
        pivotLocalY: 12.0,
        width: 57,
        height: 44),
    CementMixerPartPlacement(
        componentId: 'cmx_chute_hydraulic_barrel',
        parentId: 'cmx_rear_frame_and_railings',
        renderOrder: 28,
        worldX: 336,
        worldY: 859,
        pivotLocalX: 82.0,
        pivotLocalY: 51.0,
        width: 101,
        height: 68),
    CementMixerPartPlacement(
        componentId: 'cmx_chute_support_arm',
        parentId: 'cmx_rear_frame_and_railings',
        renderOrder: 29,
        worldX: 387,
        worldY: 791,
        pivotLocalX: 45.0,
        pivotLocalY: 45.0,
        width: 64,
        height: 82),
    CementMixerPartPlacement(
        componentId: 'cmx_discharge_chute_main',
        parentId: 'cmx_chute_pivot_assembly',
        renderOrder: 30,
        worldX: 223,
        worldY: 678,
        pivotLocalX: 212.0,
        pivotLocalY: 27.0,
        width: 266,
        height: 213),
    CementMixerPartPlacement(
        componentId: 'cmx_discharge_chute_extension',
        parentId: 'cmx_discharge_chute_main',
        renderOrder: 31,
        worldX: 213,
        worldY: 707,
        pivotLocalX: 41.0,
        pivotLocalY: 100.0,
        width: 133,
        height: 114),
    CementMixerPartPlacement(
        componentId: 'cmx_access_ladder',
        parentId: 'cmx_rear_frame_and_railings',
        renderOrder: 32,
        worldX: 363,
        worldY: 397,
        pivotLocalX: 131.5,
        pivotLocalY: 255.5,
        width: 235,
        height: 542),
    CementMixerPartPlacement(
        componentId: 'cmx_cabin_body',
        parentId: 'cmx_chassis_frame',
        renderOrder: 33,
        worldX: 1948,
        worldY: 462,
        pivotLocalX: 267.0,
        pivotLocalY: 298.0,
        width: 540,
        height: 458),
    CementMixerPartPlacement(
        componentId: 'cmx_cabin_interior',
        parentId: 'cmx_cabin_body',
        renderOrder: 34,
        worldX: 2084,
        worldY: 560,
        pivotLocalX: 139.0,
        pivotLocalY: 68.5,
        width: 278,
        height: 137),
    CementMixerPartPlacement(
        componentId: 'cmx_side_windows',
        parentId: 'cmx_cabin_body',
        renderOrder: 35,
        worldX: 2076,
        worldY: 548,
        pivotLocalX: 147.0,
        pivotLocalY: 89.5,
        width: 294,
        height: 179),
    CementMixerPartPlacement(
        componentId: 'cmx_windshield',
        parentId: 'cmx_cabin_body',
        renderOrder: 36,
        worldX: 2400,
        worldY: 536,
        pivotLocalX: 45.5,
        pivotLocalY: 90.5,
        width: 91,
        height: 181),
    CementMixerPartPlacement(
        componentId: 'cmx_cabin_door',
        parentId: 'cmx_cabin_body',
        renderOrder: 37,
        worldX: 2158,
        worldY: 672,
        pivotLocalX: 130.5,
        pivotLocalY: 115.5,
        width: 261,
        height: 231),
    CementMixerPartPlacement(
        componentId: 'cmx_side_mirrors',
        parentId: 'cmx_cabin_body',
        renderOrder: 38,
        worldX: 2242,
        worldY: 501,
        pivotLocalX: 127.0,
        pivotLocalY: 115.0,
        width: 254,
        height: 230),
    CementMixerPartPlacement(
        componentId: 'cmx_roof_beacon',
        parentId: 'cmx_cabin_body',
        renderOrder: 39,
        worldX: 2249,
        worldY: 433,
        pivotLocalX: 56.0,
        pivotLocalY: 29.0,
        width: 86,
        height: 52),
  ];
}
