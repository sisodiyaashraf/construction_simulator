/// Centralized per-vehicle world-scale, wheel/axle, and ground-contact specifications
/// calibrated against the reference [ExcavatorComponent] (258.6 px undercarriage, ~170 px cab)
/// within the 1280x720 logical gameplay viewport (`groundSurfaceY = 120.0`).
class VehicleScaleConfig {
  const VehicleScaleConfig({
    required this.vehicleId,
    required this.renderScale,
    required this.componentWidth,
    required this.componentHeight,
    required this.frontWheelRadiusPx,
    required this.rearWheelRadiusPx,
    required this.axleOffsetsX,
    this.secondaryWheelRadiusPx = 0.0,
    this.secondaryAxleOffsetsX = const <double>[],
    this.groundContactYOffset = 0.0,
    this.primaryPivotDesignOffset = const <double>[0.0, 0.0],
  });

  final String vehicleId;

  /// Base design-to-world scale multiplier applied uniformly across all vehicle sub-parts.
  final double renderScale;

  /// Overall Flame [PositionComponent] bounds in world pixels (`anchor = bottomCenter`).
  final double componentWidth;
  final double componentHeight;

  /// World-space radius (px) of front and rear wheels (bottom sits strictly at local `y = 0`).
  final double frontWheelRadiusPx;
  final double rearWheelRadiusPx;

  /// Sorted horizontal axle X offsets (world px relative to vehicle bottom-center).
  final List<double> axleOffsetsX;

  /// Optional secondary bogie wheel radius (e.g., Lowboy trailer axles).
  final double secondaryWheelRadiusPx;

  /// Sorted horizontal axle X offsets for secondary trailer/bogie in hitch-local space.
  final List<double> secondaryAxleOffsetsX;

  /// Vertical offset from component bottom anchor to ground contact line (0.0 = bottomCenter).
  final double groundContactYOffset;

  /// Primary articulation pivot in design coordinates (e.g., bed hinge, boom root, fifth wheel).
  final List<double> primaryPivotDesignOffset;

  double get frontWheelDiameterPx => frontWheelRadiusPx * 2.0;
  double get rearWheelDiameterPx => rearWheelRadiusPx * 2.0;
  double get secondaryWheelDiameterPx => secondaryWheelRadiusPx * 2.0;

  /// Reference Excavator specs (read-only benchmark, rendered via Stage 13.3 metadata).
  static const VehicleScaleConfig excavatorReference = VehicleScaleConfig(
    vehicleId: 'excavator',
    renderScale: 0.185,
    componentWidth: 400.0,
    componentHeight: 218.0,
    frontWheelRadiusPx: 37.9, // ~75.85 px undercarriage height / 2
    rearWheelRadiusPx: 37.9,
    axleOffsetsX: [-129.3, 129.3], // 1398 * 0.185 = 258.6 px track span
    primaryPivotDesignOffset: [0.0, -76.0],
  );

  /// Dump Truck calibrated from Phase 12.1 rigid-chassis alignment (M = 0.172 world px/master px):
  /// chassis hubs `[601, 1001, 2069]` locked to all 3 tyres, 54.545 px tyres (`wheelScale = 0.160`)
  /// with +14.26 px clear tandem separation (`[-127.108, -58.308, +125.388]`) centered inside both mudguards.
  static const VehicleScaleConfig dumpTruck = VehicleScaleConfig(
    vehicleId: 'dump_truck',
    renderScale: 0.172,
    componentWidth: 420.0,
    componentHeight: 200.0,
    frontWheelRadiusPx: 27.27232, // 1982 * 0.160 * 0.172 / 2 -> 54.545 px diameter
    rearWheelRadiusPx: 27.27232,
    // Master axles (601, 1001, 2069) centered around master X = 1340.0
    axleOffsetsX: [-127.108, -58.308, 125.388],
    primaryPivotDesignOffset: [-940.0, -400.56], // Rear bed hinge in master delta px
  );

  /// Telehandler calibrated to ~256 px body, ~140 px cab height, 72 px all-terrain tyres.
  static const VehicleScaleConfig telehandler = VehicleScaleConfig(
    vehicleId: 'telehandler',
    renderScale: 0.80,
    componentWidth: 440.0,
    componentHeight: 210.0,
    frontWheelRadiusPx: 36.0, // 45.0 * 0.80 -> 72.0 px diameter
    rearWheelRadiusPx: 36.0,
    axleOffsetsX: [-86.4, 86.4], // 172.8 px wheelbase
    primaryPivotDesignOffset: [-115.0, -97.0], // Rear boom pivot
  );

  /// Backhoe Loader calibrated to ~208 px tractor frame, ~130 px cab height, 75.7 px rear / 55.0 px front tyres.
  static const VehicleScaleConfig backhoeLoader = VehicleScaleConfig(
    vehicleId: 'backhoe_loader',
    renderScale: 0.86,
    componentWidth: 480.0,
    componentHeight: 220.0,
    frontWheelRadiusPx: 27.52, // 32.0 * 0.86 -> 55.04 px front tyre diameter
    rearWheelRadiusPx: 37.84, // 44.0 * 0.86 -> 75.68 px rear tyre diameter
    axleOffsetsX: [-53.32, 82.56], // 135.88 px wheelbase
    primaryPivotDesignOffset: [-108.0, -46.0], // Rear excavator kingpost
  );

  /// Heavy Haul + Lowboy calibrated to ~569 px combined rig, 53.2 px semi wheels & 43.7 px tri-axle trailer tyres.
  static const VehicleScaleConfig heavyHaul = VehicleScaleConfig(
    vehicleId: 'heavy_haul',
    renderScale: 0.95,
    componentWidth: 760.0,
    componentHeight: 220.0,
    frontWheelRadiusPx: 26.6, // 28.0 * 0.95 -> 53.2 px tractor wheel diameter
    rearWheelRadiusPx: 26.6,
    // Tractor rear tandem -112.1 & -47.5 (64.6 px c-c > 53.2 px dia), front steer +91.2
    axleOffsetsX: [-112.1, -47.5, 91.2],
    secondaryWheelRadiusPx: 21.85, // 23.0 * 0.95 -> 43.7 px trailer wheel diameter
    // Trailer tri-axle offsets in hitch space (-305.9, -254.6, -203.3 -> 51.3 px c-c > 43.7 px dia)
    secondaryAxleOffsetsX: [-305.9, -254.6, -203.3],
    primaryPivotDesignOffset: [-84.0, -50.0], // Fifth-wheel hitch pivot
  );

  /// Mobile Crane calibrated to ~313 px 4-axle carrier, ~160 px turret height, 51.5 px all-terrain tyres.
  static const VehicleScaleConfig mobileCrane = VehicleScaleConfig(
    vehicleId: 'mobile_crane',
    renderScale: 0.92,
    componentWidth: 520.0,
    componentHeight: 240.0,
    frontWheelRadiusPx: 25.76, // 28.0 * 0.92 -> 51.52 px wheel diameter
    rearWheelRadiusPx: 25.76,
    // Dual tandem pairs: (-121.44, -62.56) and (+53.36, +112.24) -> 58.88 px c-c (> 51.52 px dia)
    axleOffsetsX: [-121.44, -62.56, 53.36, 112.24],
    primaryPivotDesignOffset: [-20.0, -55.0], // Slewing turret center
  );

  static const List<VehicleScaleConfig> calibratedFleet = <VehicleScaleConfig>[
    excavatorReference,
    dumpTruck,
    telehandler,
    backhoeLoader,
    heavyHaul,
    mobileCrane,
  ];
}
