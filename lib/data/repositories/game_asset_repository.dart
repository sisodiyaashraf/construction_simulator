import 'dart:ui' as ui;
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/foundation.dart';
import '../../core/utils/asset_path_resolver.dart';
import '../../game/environment/environment_parallax_controller.dart';
import '../../game/environment/environment_v2_1_catalog.dart';
import '../../game/environment/terrain_surface_profile.dart';
import '../models/excavator_component_metadata.dart';
import '../models/game_asset_definition.dart';
import '../models/game_manifest_validation.dart';

/// Exception thrown when a required game asset cannot be found or loaded.
class GameAssetNotFoundException implements Exception {
  const GameAssetNotFoundException(this.message);
  final String message;

  @override
  String toString() => 'GameAssetNotFoundException: $message';
}

/// Availability status for articulated excavator component artwork.
class ExcavatorArtworkStatus {
  const ExcavatorArtworkStatus({
    required this.hasCompleteVisual,
    required this.availablePartialParts,
    required this.missingRequiredParts,
  });

  final bool hasCompleteVisual;
  final Map<String, String> availablePartialParts;
  final List<String> missingRequiredParts;

  bool get isReadyForFullRigging => missingRequiredParts.isEmpty;
}

/// Container holding cached [Sprite] instances for modular excavator assembly.
class ExcavatorSpriteSet {
  const ExcavatorSpriteSet({
    this.undercarriage,
    this.chassis,
    this.cabin,
    this.boom,
    this.stick,
    this.bucket,
    this.cylinderBarrel,
    this.pistonRod,
    this.fallbackIllustration,
  });

  final Sprite? undercarriage;
  final Sprite? chassis;
  final Sprite? cabin;
  final Sprite? boom;
  final Sprite? stick;
  final Sprite? bucket;
  final Sprite? cylinderBarrel;
  final Sprite? pistonRod;
  final Sprite? fallbackIllustration;

  /// Core structural parts required to render the articulated side-view excavator.
  bool get hasCoreArticulatedParts =>
      undercarriage != null &&
      chassis != null &&
      cabin != null &&
      boom != null &&
      stick != null &&
      bucket != null;

  /// All eight approved Stage 13.3 component sprites loaded cleanly.
  bool get hasAllEightComponents =>
      hasCoreArticulatedParts &&
      cylinderBarrel != null &&
      pistonRod != null;

  int get loadedComponentCount {
    int count = 0;
    if (undercarriage != null) count++;
    if (chassis != null) count++;
    if (cabin != null) count++;
    if (boom != null) count++;
    if (stick != null) count++;
    if (bucket != null) count++;
    if (cylinderBarrel != null) count++;
    if (pistonRod != null) count++;
    return count;
  }

  List<String> get missingComponentKeys {
    final missing = <String>[];
    if (undercarriage == null) missing.add('undercarriage');
    if (chassis == null) missing.add('chassis');
    if (cabin == null) missing.add('cabin');
    if (boom == null) missing.add('boom');
    if (stick == null) missing.add('stick');
    if (bucket == null) missing.add('bucket');
    if (cylinderBarrel == null) missing.add('hydraulic_cylinder');
    if (pistonRod == null) missing.add('hydraulic_rod');
    return missing;
  }
}

/// Repository managing registered game asset definitions, manifests, and Flame preloading.
class GameAssetRepository {
  GameAssetRepository({
    Map<String, GameAssetDefinition>? customManifest,
  }) : _activeManifest = customManifest ?? _defaultManifest;

  /// Dedicated texture cache for Environment V2.1 parallax layers, ground
  /// textures, and world objects so background environment decoding never races
  /// with vehicle sprite decode accounting in `game.images`.
  final Images environmentImages = Images();

  static const String componentManifestAssetPath =
      'assets/metadata/excavator_components/excavator_components_manifest.json';

  static const String idUndercarriage = 'excavator_undercarriage';
  static const String idChassis = 'excavator_chassis';
  static const String idCabin = 'excavator_cabin';
  static const String idBoom = 'excavator_boom';
  static const String idStick = 'excavator_stick';
  static const String idBucket = 'excavator_bucket';
  static const String idCylinderBarrel = 'excavator_cylinder_barrel';
  static const String idPistonRod = 'excavator_piston_rod';

  static const String idDumpTruckChassis = 'dumptruck_chassis';
  static const String idDumpTruckCab = 'dumptruck_cab';
  static const String idDumpTruckBed = 'dumptruck_bed';
  static const String idDumpTruckFrontWheel = 'dumptruck_front_wheel';
  static const String idDumpTruckRearWheel = 'dumptruck_rear_wheel';
  static const String idDumpTruckHydraulicCylinder = 'dumptruck_hydraulic_cylinder';
  static const String idDumpTruckPistonRod = 'dumptruck_piston_rod';
  static const String idDumpTruckBedHinge = 'dumptruck_bed_hinge';
  static const String idDumpTruckTailgate = 'dumptruck_tailgate';
  static const String idDumpTruckFrontMudguard = 'dumptruck_front_mudguard';
  static const String idDumpTruckRearMudguard = 'dumptruck_rear_mudguard';
  static const String idDumpTruckFuelTank = 'dumptruck_fuel_tank';
  static const String idDumpTruckExhaustStack = 'dumptruck_exhaust_stack';
  static const String idDumpTruckSpareTireCarrier = 'dumptruck_spare_tire_carrier';
  static const String idDumpTruckUtilityToolbox = 'dumptruck_utility_toolbox';

  static const String idTelehandlerChassis = 'telehandler_chassis';
  static const String idTelehandlerCounterweight = 'telehandler_counterweight';
  static const String idTelehandlerCab = 'telehandler_cab';
  static const String idTelehandlerFrontWheel = 'telehandler_front_wheel';
  static const String idTelehandlerRearWheel = 'telehandler_rear_wheel';
  static const String idTelehandlerFrontMudguard = 'telehandler_front_mudguard';
  static const String idTelehandlerRearMudguard = 'telehandler_rear_mudguard';
  static const String idTelehandlerBoomBase = 'telehandler_boom_base';
  static const String idTelehandlerBoomInner = 'telehandler_boom_inner';
  static const String idTelehandlerBoomHeadCoupler =
      'telehandler_boom_head_coupler';
  static const String idTelehandlerBoomHydraulicCylinder =
      'telehandler_boom_hydraulic_cylinder';
  static const String idTelehandlerBoomHydraulicPiston =
      'telehandler_boom_hydraulic_piston';
  static const String idTelehandlerForkCarriage = 'telehandler_fork_carriage';
  static const String idTelehandlerForkPair = 'telehandler_fork_pair';
  static const String idTelehandlerOutrigger = 'telehandler_outrigger';
  static const String idTelehandlerHeadlights = 'telehandler_headlights';
  static const String idTelehandlerRearLights = 'telehandler_rear_lights';
  static const String idTelehandlerRoofBeacon = 'telehandler_roof_beacon';
  static const String idTelehandlerExhaustPipe = 'telehandler_exhaust_pipe';

  static const String idBackhoeChassis = 'backhoe_chassis';
  static const String idBackhoeCounterweight = 'backhoe_counterweight';
  static const String idBackhoeCab = 'backhoe_cab';
  static const String idBackhoeFrontMudguard = 'backhoe_front_mudguard';
  static const String idBackhoeRearMudguard = 'backhoe_rear_mudguard';
  static const String idBackhoeFrontArm = 'backhoe_front_arm';
  static const String idBackhoeFrontBucket = 'backhoe_front_bucket';
  static const String idBackhoeRearBoom = 'backhoe_rear_boom';
  static const String idBackhoeRearDipper = 'backhoe_rear_dipper';
  static const String idBackhoeRearBucket = 'backhoe_rear_bucket';
  static const String idBackhoeStabilizerLeg = 'backhoe_stabilizer_leg';
  static const String idBackhoeHeadlights = 'backhoe_headlights';
  static const String idBackhoeRearLights = 'backhoe_rear_lights';
  static const String idBackhoeRoofBeacon = 'backhoe_roof_beacon';
  static const String idBackhoeExhaustPipe = 'backhoe_exhaust_pipe';
  static const String idBackhoeFrontLiftCylinder = 'backhoe_front_lift_cylinder';
  static const String idBackhoeFrontLiftPiston = 'backhoe_front_lift_piston';
  static const String idBackhoeFrontBucketCylinder = 'backhoe_front_bucket_cylinder';
  static const String idBackhoeFrontBucketPiston = 'backhoe_front_bucket_piston';
  static const String idBackhoeRearBoomCylinder = 'backhoe_rear_boom_cylinder';
  static const String idBackhoeRearBoomPiston = 'backhoe_rear_boom_piston';
  static const String idBackhoeRearDipperCylinder = 'backhoe_rear_dipper_cylinder';
  static const String idBackhoeRearDipperPiston = 'backhoe_rear_dipper_piston';
  static const String idBackhoeRearBucketCylinder = 'backhoe_rear_bucket_cylinder';
  static const String idBackhoeRearBucketPiston = 'backhoe_rear_bucket_piston';
  static const String idBackhoeStabilizerCylinder = 'backhoe_stabilizer_cylinder';
  static const String idBackhoeStabilizerPiston = 'backhoe_stabilizer_piston';
  static const String idBackhoeFrontWheel = 'backhoe_front_wheel';
  static const String idBackhoeRearWheel = 'backhoe_rear_wheel';
  static const String idBackhoeStabilizer = 'backhoe_stabilizer';

  static const String idHeavyHaulChassis = 'heavyhaul_chassis';
  static const String idHeavyHaulCab = 'heavyhaul_cab';
  static const String idHeavyHaulWheel = 'heavyhaul_wheel';
  static const String idLowboyDeck = 'lowboy_deck';
  static const String idLowboyGooseneck = 'lowboy_gooseneck';
  static const String idLowboyRamp = 'lowboy_ramp';
  static const String idLowboyWheel = 'lowboy_wheel';

  // Mobile Crane V5 (38 modular components)
  static const String idCraneV5CarrierChassis = 'crane_v5_carrier_chassis';
  static const String idCraneV5DriverCabin = 'crane_v5_driver_cabin';
  static const String idCraneV5CarrierEngineHood = 'crane_v5_carrier_engine_hood';
  static const String idCraneV5CarrierExhaust = 'crane_v5_carrier_exhaust';
  static const String idCraneV5CarrierFuelTank = 'crane_v5_carrier_fuel_tank';
  static const String idCraneV5CarrierLadder = 'crane_v5_carrier_ladder';
  static const String idCraneV5CarrierMudguards = 'crane_v5_carrier_mudguards';
  static const String idCraneV5CarrierStoragePanels = 'crane_v5_carrier_storage_panels';
  static const String idCraneV5WheelAxle1 = 'crane_v5_wheel_axle_1';
  static const String idCraneV5WheelAxle2 = 'crane_v5_wheel_axle_2';
  static const String idCraneV5WheelAxle3 = 'crane_v5_wheel_axle_3';
  static const String idCraneV5WheelAxle4 = 'crane_v5_wheel_axle_4';
  static const String idCraneV5WheelAxle5 = 'crane_v5_wheel_axle_5';
  static const String idCraneV5SlewingPlatform = 'crane_v5_slewing_platform';
  static const String idCraneV5RotatingSuperstructure = 'crane_v5_rotating_superstructure';
  static const String idCraneV5UpperOperatorCabin = 'crane_v5_upper_operator_cabin';
  static const String idCraneV5Counterweight = 'crane_v5_counterweight';
  static const String idCraneV5CounterweightTray = 'crane_v5_counterweight_tray';
  static const String idCraneV5SuperstructureHandrail = 'crane_v5_superstructure_handrail';
  static const String idCraneV5WinchPlatform = 'crane_v5_winch_platform';
  static const String idCraneV5WinchDrum = 'crane_v5_winch_drum';
  static const String idCraneV5BoomBase = 'crane_v5_boom_base';
  static const String idCraneV5BoomSection1 = 'crane_v5_boom_section_1';
  static const String idCraneV5BoomSection2 = 'crane_v5_boom_section_2';
  static const String idCraneV5BoomSection3 = 'crane_v5_boom_section_3';
  static const String idCraneV5BoomHead = 'crane_v5_boom_head';
  static const String idCraneV5BoomTopPulley = 'crane_v5_boom_top_pulley';
  static const String idCraneV5BoomBottomPulley = 'crane_v5_boom_bottom_pulley';
  static const String idCraneV5LuffingCylinderBarrel = 'crane_v5_luffing_cylinder_barrel';
  static const String idCraneV5LuffingPistonRod = 'crane_v5_luffing_piston_rod';
  static const String idCraneV5HydraulicClevisPin = 'crane_v5_hydraulic_clevis_pin';
  static const String idCraneV5CableAttachment = 'crane_v5_cable_attachment';
  static const String idCraneV5HookBlock = 'crane_v5_hook_block';
  static const String idCraneV5LiftingHook = 'crane_v5_lifting_hook';
  static const String idCraneV5OutriggerHousing = 'crane_v5_outrigger_housing';
  static const String idCraneV5OutriggerBeam = 'crane_v5_outrigger_beam';
  static const String idCraneV5OutriggerLeg = 'crane_v5_outrigger_leg';
  static const String idCraneV5OutriggerFootpad = 'crane_v5_outrigger_footpad';

  // Mobile Crane V6.1.1 (45 modular components)
  static const String idCraneV611WheelAxle1 = 'crane_v6_1_1_wheel_axle_1';
  static const String idCraneV611WheelAxle2 = 'crane_v6_1_1_wheel_axle_2';
  static const String idCraneV611WheelAxle3 = 'crane_v6_1_1_wheel_axle_3';
  static const String idCraneV611WheelAxle4 = 'crane_v6_1_1_wheel_axle_4';
  static const String idCraneV611WheelAxle5 = 'crane_v6_1_1_wheel_axle_5';
  static const String idCraneV611DriverCabin = 'crane_v6_1_1_driver_cabin';
  static const String idCraneV611CarrierExhaust = 'crane_v6_1_1_carrier_exhaust';
  static const String idCraneV611CarrierEngineHood = 'crane_v6_1_1_carrier_engine_hood';
  static const String idCraneV611CarrierFuelTank = 'crane_v6_1_1_carrier_fuel_tank';
  static const String idCraneV611CarrierLadder = 'crane_v6_1_1_carrier_ladder';
  static const String idCraneV611CarrierStoragePanels = 'crane_v6_1_1_carrier_storage_panels';
  static const String idCraneV611CarrierMudguards = 'crane_v6_1_1_carrier_mudguards';
  static const String idCraneV611SlewingPlatform = 'crane_v6_1_1_slewing_platform';
  static const String idCraneV611Counterweight = 'crane_v6_1_1_counterweight';
  static const String idCraneV611RotatingSuperstructure = 'crane_v6_1_1_rotating_superstructure';
  static const String idCraneV611RearRopeGuidePulley = 'crane_v6_1_1_rear_rope_guide_pulley';
  static const String idCraneV611RearRopeGuideBracket = 'crane_v6_1_1_rear_rope_guide_bracket';
  static const String idCraneV611Handrail = 'crane_v6_1_1_handrail';
  static const String idCraneV611WinchDrum = 'crane_v6_1_1_winch_drum';
  static const String idCraneV611WinchPlatform = 'crane_v6_1_1_winch_platform';
  static const String idCraneV611BoomSection1 = 'crane_v6_1_1_boom_section_1';
  static const String idCraneV611BoomSection2 = 'crane_v6_1_1_boom_section_2';
  static const String idCraneV611BoomSection3 = 'crane_v6_1_1_boom_section_3';
  static const String idCraneV611BoomTipPulley = 'crane_v6_1_1_boom_tip_pulley';
  static const String idCraneV611BoomLowerPulley = 'crane_v6_1_1_boom_lower_pulley';
  static const String idCraneV611BoomHead = 'crane_v6_1_1_boom_head';
  static const String idCraneV611HydraulicClevisPin = 'crane_v6_1_1_hydraulic_clevis_pin';
  static const String idCraneV611CableAttachment = 'crane_v6_1_1_cable_attachment';
  static const String idCraneV611HookBlock = 'crane_v6_1_1_hook_block';
  static const String idCraneV611LiftingHook = 'crane_v6_1_1_lifting_hook';
  static const String idCraneV611MidOutriggerHousing = 'crane_v6_1_1_mid_outrigger_housing';
  static const String idCraneV611MidOutriggerFootpad = 'crane_v6_1_1_mid_outrigger_footpad';
  static const String idCraneV611OutriggerLeg = 'crane_v6_1_1_outrigger_leg';
  static const String idCraneV611OutriggerFootpad = 'crane_v6_1_1_outrigger_footpad';
  static const String idCraneV611UpperCabGlass = 'crane_v6_1_1_upper_cab_glass';
  static const String idCraneV611LuffingCylinderBarrel = 'crane_v6_1_1_luffing_cylinder_barrel';
  static const String idCraneV611LuffingPistonRod = 'crane_v6_1_1_luffing_piston_rod';
  static const String idCraneV611CarrierChassis = 'crane_v6_1_1_carrier_chassis';
  static const String idCraneV611OutriggerHousing = 'crane_v6_1_1_outrigger_housing';
  static const String idCraneV611RearOutriggerPiston = 'crane_v6_1_1_rear_outrigger_piston';
  static const String idCraneV611MidOutriggerPiston = 'crane_v6_1_1_mid_outrigger_piston';
  static const String idCraneV611UpperCabFrame = 'crane_v6_1_1_upper_cab_frame';
  static const String idCraneV611UpperOperatorCabin = 'crane_v6_1_1_upper_operator_cabin';
  static const String idCraneV611BoomBase = 'crane_v6_1_1_boom_base';
  static const String idCraneV611OutriggerBeam = 'crane_v6_1_1_outrigger_beam';

  // Mobile Crane V6.1.2 (45 corrected modular components)
  static const String idCraneV612WheelAxle1 = 'crane_v6_1_2_wheel_axle_1';
  static const String idCraneV612WheelAxle2 = 'crane_v6_1_2_wheel_axle_2';
  static const String idCraneV612WheelAxle3 = 'crane_v6_1_2_wheel_axle_3';
  static const String idCraneV612WheelAxle4 = 'crane_v6_1_2_wheel_axle_4';
  static const String idCraneV612WheelAxle5 = 'crane_v6_1_2_wheel_axle_5';
  static const String idCraneV612DriverCabin = 'crane_v6_1_2_driver_cabin';
  static const String idCraneV612CarrierExhaust = 'crane_v6_1_2_carrier_exhaust';
  static const String idCraneV612CarrierEngineHood = 'crane_v6_1_2_carrier_engine_hood';
  static const String idCraneV612CarrierFuelTank = 'crane_v6_1_2_carrier_fuel_tank';
  static const String idCraneV612CarrierLadder = 'crane_v6_1_2_carrier_ladder';
  static const String idCraneV612CarrierStoragePanels = 'crane_v6_1_2_carrier_storage_panels';
  static const String idCraneV612CarrierMudguards = 'crane_v6_1_2_carrier_mudguards';
  static const String idCraneV612SlewingPlatform = 'crane_v6_1_2_slewing_platform';
  static const String idCraneV612Counterweight = 'crane_v6_1_2_counterweight';
  static const String idCraneV612RotatingSuperstructure = 'crane_v6_1_2_rotating_superstructure';
  static const String idCraneV612RearRopeGuidePulley = 'crane_v6_1_2_rear_rope_guide_pulley';
  static const String idCraneV612RearRopeGuideBracket = 'crane_v6_1_2_rear_rope_guide_bracket';
  static const String idCraneV612Handrail = 'crane_v6_1_2_handrail';
  static const String idCraneV612WinchDrum = 'crane_v6_1_2_winch_drum';
  static const String idCraneV612WinchPlatform = 'crane_v6_1_2_winch_platform';
  static const String idCraneV612BoomSection1 = 'crane_v6_1_2_boom_section_1';
  static const String idCraneV612BoomSection2 = 'crane_v6_1_2_boom_section_2';
  static const String idCraneV612BoomSection3 = 'crane_v6_1_2_boom_section_3';
  static const String idCraneV612BoomTipPulley = 'crane_v6_1_2_boom_tip_pulley';
  static const String idCraneV612BoomLowerPulley = 'crane_v6_1_2_boom_lower_pulley';
  static const String idCraneV612BoomHead = 'crane_v6_1_2_boom_head';
  static const String idCraneV612HydraulicClevisPin = 'crane_v6_1_2_hydraulic_clevis_pin';
  static const String idCraneV612CableAttachment = 'crane_v6_1_2_cable_attachment';
  static const String idCraneV612HookBlock = 'crane_v6_1_2_hook_block';
  static const String idCraneV612LiftingHook = 'crane_v6_1_2_lifting_hook';
  static const String idCraneV612MidOutriggerHousing = 'crane_v6_1_2_mid_outrigger_housing';
  static const String idCraneV612MidOutriggerFootpad = 'crane_v6_1_2_mid_outrigger_footpad';
  static const String idCraneV612OutriggerLeg = 'crane_v6_1_2_outrigger_leg';
  static const String idCraneV612OutriggerFootpad = 'crane_v6_1_2_outrigger_footpad';
  static const String idCraneV612UpperCabGlass = 'crane_v6_1_2_upper_cab_glass';
  static const String idCraneV612LuffingCylinderBarrel = 'crane_v6_1_2_luffing_cylinder_barrel';
  static const String idCraneV612LuffingPistonRod = 'crane_v6_1_2_luffing_piston_rod';
  static const String idCraneV612CarrierChassis = 'crane_v6_1_2_carrier_chassis';
  static const String idCraneV612OutriggerHousing = 'crane_v6_1_2_outrigger_housing';
  static const String idCraneV612RearOutriggerPiston = 'crane_v6_1_2_rear_outrigger_piston';
  static const String idCraneV612MidOutriggerPiston = 'crane_v6_1_2_mid_outrigger_piston';
  static const String idCraneV612UpperCabFrame = 'crane_v6_1_2_upper_cab_frame';
  static const String idCraneV612UpperOperatorCabin = 'crane_v6_1_2_upper_operator_cabin';
  static const String idCraneV612BoomBase = 'crane_v6_1_2_boom_base';
  static const String idCraneV612OutriggerBeam = 'crane_v6_1_2_outrigger_beam';

  // Mobile Crane V6.1.3 (45 refined modular components)
  static const String idCraneV613WheelAxle1 = 'crane_v6_1_3_wheel_axle_1';
  static const String idCraneV613WheelAxle2 = 'crane_v6_1_3_wheel_axle_2';
  static const String idCraneV613WheelAxle3 = 'crane_v6_1_3_wheel_axle_3';
  static const String idCraneV613WheelAxle4 = 'crane_v6_1_3_wheel_axle_4';
  static const String idCraneV613WheelAxle5 = 'crane_v6_1_3_wheel_axle_5';
  static const String idCraneV613DriverCabin = 'crane_v6_1_3_driver_cabin';
  static const String idCraneV613CarrierExhaust = 'crane_v6_1_3_carrier_exhaust';
  static const String idCraneV613CarrierEngineHood = 'crane_v6_1_3_carrier_engine_hood';
  static const String idCraneV613CarrierFuelTank = 'crane_v6_1_3_carrier_fuel_tank';
  static const String idCraneV613CarrierLadder = 'crane_v6_1_3_carrier_ladder';
  static const String idCraneV613CarrierStoragePanels = 'crane_v6_1_3_carrier_storage_panels';
  static const String idCraneV613CarrierMudguards = 'crane_v6_1_3_carrier_mudguards';
  static const String idCraneV613SlewingPlatform = 'crane_v6_1_3_slewing_platform';
  static const String idCraneV613Counterweight = 'crane_v6_1_3_counterweight';
  static const String idCraneV613RotatingSuperstructure = 'crane_v6_1_3_rotating_superstructure';
  static const String idCraneV613RearRopeGuidePulley = 'crane_v6_1_3_rear_rope_guide_pulley';
  static const String idCraneV613RearRopeGuideBracket = 'crane_v6_1_3_rear_rope_guide_bracket';
  static const String idCraneV613Handrail = 'crane_v6_1_3_handrail';
  static const String idCraneV613WinchDrum = 'crane_v6_1_3_winch_drum';
  static const String idCraneV613WinchPlatform = 'crane_v6_1_3_winch_platform';
  static const String idCraneV613BoomSection1 = 'crane_v6_1_3_boom_section_1';
  static const String idCraneV613BoomSection2 = 'crane_v6_1_3_boom_section_2';
  static const String idCraneV613BoomSection3 = 'crane_v6_1_3_boom_section_3';
  static const String idCraneV613BoomTipPulley = 'crane_v6_1_3_boom_tip_pulley';
  static const String idCraneV613BoomLowerPulley = 'crane_v6_1_3_boom_lower_pulley';
  static const String idCraneV613BoomHead = 'crane_v6_1_3_boom_head';
  static const String idCraneV613HydraulicClevisPin = 'crane_v6_1_3_hydraulic_clevis_pin';
  static const String idCraneV613CableAttachment = 'crane_v6_1_3_cable_attachment';
  static const String idCraneV613HookBlock = 'crane_v6_1_3_hook_block';
  static const String idCraneV613LiftingHook = 'crane_v6_1_3_lifting_hook';
  static const String idCraneV613MidOutriggerHousing = 'crane_v6_1_3_mid_outrigger_housing';
  static const String idCraneV613MidOutriggerFootpad = 'crane_v6_1_3_mid_outrigger_footpad';
  static const String idCraneV613OutriggerLeg = 'crane_v6_1_3_outrigger_leg';
  static const String idCraneV613OutriggerFootpad = 'crane_v6_1_3_outrigger_footpad';
  static const String idCraneV613UpperCabGlass = 'crane_v6_1_3_upper_cab_glass';
  static const String idCraneV613LuffingCylinderBarrel = 'crane_v6_1_3_luffing_cylinder_barrel';
  static const String idCraneV613LuffingPistonRod = 'crane_v6_1_3_luffing_piston_rod';
  static const String idCraneV613CarrierChassis = 'crane_v6_1_3_carrier_chassis';
  static const String idCraneV613OutriggerHousing = 'crane_v6_1_3_outrigger_housing';
  static const String idCraneV613RearOutriggerPiston = 'crane_v6_1_3_rear_outrigger_piston';
  static const String idCraneV613MidOutriggerPiston = 'crane_v6_1_3_mid_outrigger_piston';
  static const String idCraneV613UpperCabFrame = 'crane_v6_1_3_upper_cab_frame';
  static const String idCraneV613UpperOperatorCabin = 'crane_v6_1_3_upper_operator_cabin';
  static const String idCraneV613BoomBase = 'crane_v6_1_3_boom_base';
  static const String idCraneV613OutriggerBeam = 'crane_v6_1_3_outrigger_beam';

  // Mobile Crane V6.1.4 (45 refined modular components)
  static const String idCraneV614WheelAxle1 = 'crane_v6_1_4_wheel_axle_1';
  static const String idCraneV614WheelAxle2 = 'crane_v6_1_4_wheel_axle_2';
  static const String idCraneV614WheelAxle3 = 'crane_v6_1_4_wheel_axle_3';
  static const String idCraneV614WheelAxle4 = 'crane_v6_1_4_wheel_axle_4';
  static const String idCraneV614WheelAxle5 = 'crane_v6_1_4_wheel_axle_5';
  static const String idCraneV614DriverCabin = 'crane_v6_1_4_driver_cabin';
  static const String idCraneV614CarrierExhaust = 'crane_v6_1_4_carrier_exhaust';
  static const String idCraneV614CarrierEngineHood = 'crane_v6_1_4_carrier_engine_hood';
  static const String idCraneV614CarrierFuelTank = 'crane_v6_1_4_carrier_fuel_tank';
  static const String idCraneV614CarrierLadder = 'crane_v6_1_4_carrier_ladder';
  static const String idCraneV614CarrierStoragePanels = 'crane_v6_1_4_carrier_storage_panels';
  static const String idCraneV614CarrierMudguards = 'crane_v6_1_4_carrier_mudguards';
  static const String idCraneV614SlewingPlatform = 'crane_v6_1_4_slewing_platform';
  static const String idCraneV614Counterweight = 'crane_v6_1_4_counterweight';
  static const String idCraneV614RotatingSuperstructure = 'crane_v6_1_4_rotating_superstructure';
  static const String idCraneV614RearRopeGuidePulley = 'crane_v6_1_4_rear_rope_guide_pulley';
  static const String idCraneV614RearRopeGuideBracket = 'crane_v6_1_4_rear_rope_guide_bracket';
  static const String idCraneV614Handrail = 'crane_v6_1_4_handrail';
  static const String idCraneV614WinchDrum = 'crane_v6_1_4_winch_drum';
  static const String idCraneV614WinchPlatform = 'crane_v6_1_4_winch_platform';
  static const String idCraneV614BoomSection1 = 'crane_v6_1_4_boom_section_1';
  static const String idCraneV614BoomSection2 = 'crane_v6_1_4_boom_section_2';
  static const String idCraneV614BoomSection3 = 'crane_v6_1_4_boom_section_3';
  static const String idCraneV614BoomTipPulley = 'crane_v6_1_4_boom_tip_pulley';
  static const String idCraneV614BoomLowerPulley = 'crane_v6_1_4_boom_lower_pulley';
  static const String idCraneV614BoomHead = 'crane_v6_1_4_boom_head';
  static const String idCraneV614HydraulicClevisPin = 'crane_v6_1_4_hydraulic_clevis_pin';
  static const String idCraneV614CableAttachment = 'crane_v6_1_4_cable_attachment';
  static const String idCraneV614HookBlock = 'crane_v6_1_4_hook_block';
  static const String idCraneV614LiftingHook = 'crane_v6_1_4_lifting_hook';
  static const String idCraneV614MidOutriggerHousing = 'crane_v6_1_4_mid_outrigger_housing';
  static const String idCraneV614MidOutriggerFootpad = 'crane_v6_1_4_mid_outrigger_footpad';
  static const String idCraneV614OutriggerLeg = 'crane_v6_1_4_outrigger_leg';
  static const String idCraneV614OutriggerFootpad = 'crane_v6_1_4_outrigger_footpad';
  static const String idCraneV614UpperCabGlass = 'crane_v6_1_4_upper_cab_glass';
  static const String idCraneV614LuffingCylinderBarrel = 'crane_v6_1_4_luffing_cylinder_barrel';
  static const String idCraneV614LuffingPistonRod = 'crane_v6_1_4_luffing_piston_rod';
  static const String idCraneV614CarrierChassis = 'crane_v6_1_4_carrier_chassis';
  static const String idCraneV614OutriggerHousing = 'crane_v6_1_4_outrigger_housing';
  static const String idCraneV614RearOutriggerPiston = 'crane_v6_1_4_rear_outrigger_piston';
  static const String idCraneV614MidOutriggerPiston = 'crane_v6_1_4_mid_outrigger_piston';
  static const String idCraneV614UpperCabFrame = 'crane_v6_1_4_upper_cab_frame';
  static const String idCraneV614UpperOperatorCabin = 'crane_v6_1_4_upper_operator_cabin';
  static const String idCraneV614BoomBase = 'crane_v6_1_4_boom_base';
  static const String idCraneV614OutriggerBeam = 'crane_v6_1_4_outrigger_beam';

  // Cement Mixer Truck V1.2 (39 modular components)
  static const String idCmxChassisFrame = 'cmx_chassis_frame';
  static const String idCmxSuspensionTandem = 'cmx_suspension_tandem';
  static const String idCmxRearBumper = 'cmx_rear_bumper';
  static const String idCmxRearLights = 'cmx_rear_lights';
  static const String idCmxFuelTank = 'cmx_fuel_tank';
  static const String idCmxAirTanks = 'cmx_air_tanks';
  static const String idCmxBatteryToolbox = 'cmx_battery_toolbox';
  static const String idCmxRearWheelArches = 'cmx_rear_wheel_arches';
  static const String idCmxMidWheelArch = 'cmx_mid_wheel_arch';
  static const String idCmxFrontWheelArch = 'cmx_front_wheel_arch';
  static const String idCmxFrontBumper = 'cmx_front_bumper';
  static const String idCmxFrontLights = 'cmx_front_lights';
  static const String idCmxSideSteps = 'cmx_side_steps';
  static const String idCmxWheelAxle1 = 'cmx_wheel_axle_1';
  static const String idCmxWheelAxle2 = 'cmx_wheel_axle_2';
  static const String idCmxWheelAxle3 = 'cmx_wheel_axle_3';
  static const String idCmxWheelAxle4 = 'cmx_wheel_axle_4';
  static const String idCmxMixingDrum = 'cmx_mixing_drum';
  static const String idCmxDrumFrontSupport = 'cmx_drum_front_support';
  static const String idCmxDrumDriveMotor = 'cmx_drum_drive_motor';
  static const String idCmxWaterTank = 'cmx_water_tank';
  static const String idCmxDrumRearSupport = 'cmx_drum_rear_support';
  static const String idCmxExhaustStack = 'cmx_exhaust_stack';
  static const String idCmxLoadingHopper = 'cmx_loading_hopper';
  static const String idCmxRearFrameAndRailings = 'cmx_rear_frame_and_railings';
  static const String idCmxChutePivotAssembly = 'cmx_chute_pivot_assembly';
  static const String idCmxChuteHydraulicPiston = 'cmx_chute_hydraulic_piston';
  static const String idCmxChuteHydraulicBarrel = 'cmx_chute_hydraulic_barrel';
  static const String idCmxChuteSupportArm = 'cmx_chute_support_arm';
  static const String idCmxDischargeChuteMain = 'cmx_discharge_chute_main';
  static const String idCmxDischargeChuteExtension = 'cmx_discharge_chute_extension';
  static const String idCmxAccessLadder = 'cmx_access_ladder';
  static const String idCmxCabinBody = 'cmx_cabin_body';
  static const String idCmxCabinInterior = 'cmx_cabin_interior';
  static const String idCmxSideWindows = 'cmx_side_windows';
  static const String idCmxWindshield = 'cmx_windshield';
  static const String idCmxCabinDoor = 'cmx_cabin_door';
  static const String idCmxSideMirrors = 'cmx_side_mirrors';
  static const String idCmxRoofBeacon = 'cmx_roof_beacon';

  // Compatibility aliases pointing strictly to V5 assets (no old artwork fallback)
  static const String idCraneChassis = idCraneV5CarrierChassis;
  static const String idCraneCab = idCraneV5DriverCabin;
  static const String idCraneSuperstructure = idCraneV5RotatingSuperstructure;
  static const String idCraneBoomBase = idCraneV5BoomBase;
  static const String idCraneBoomInner = idCraneV5BoomSection1;
  static const String idCraneHookBlock = idCraneV5HookBlock;
  static const String idCraneWheel = idCraneV5WheelAxle1;
  static const String idCraneOutrigger = idCraneV5OutriggerLeg;

  /// Semantic alias matching the Phase 12.2 combined rear tandem mudguard sprite.
  static const String idDumpTruckRearTandemMudguard = idDumpTruckRearMudguard;

  /// Asset IDs belonging to the Phase 12 Dump Truck (used to defer decoding
  /// its high-resolution lateral sprites when booting directly into Excavator missions).
  static const Set<String> dumpTruckAssetIds = {
    idDumpTruckChassis,
    idDumpTruckCab,
    idDumpTruckBed,
    idDumpTruckFrontMudguard,
    idDumpTruckRearMudguard,
    idDumpTruckFrontWheel,
    idDumpTruckRearWheel,
    idDumpTruckHydraulicCylinder,
    idDumpTruckTailgate,
    idDumpTruckFuelTank,
    idDumpTruckExhaustStack,
    idDumpTruckSpareTireCarrier,
    idDumpTruckUtilityToolbox,
    idDumpTruckPistonRod,
  };

  /// Asset IDs belonging to the Phase 13.1/13.2 Telehandler (used to defer
  /// decoding its modular sprites until Level 5 or Telehandler mode is active).
  static const Set<String> telehandlerAssetIds = {
    idTelehandlerChassis,
    idTelehandlerCounterweight,
    idTelehandlerCab,
    idTelehandlerFrontWheel,
    idTelehandlerRearWheel,
    idTelehandlerFrontMudguard,
    idTelehandlerRearMudguard,
    idTelehandlerBoomBase,
    idTelehandlerBoomInner,
    idTelehandlerBoomHeadCoupler,
    idTelehandlerBoomHydraulicCylinder,
    idTelehandlerBoomHydraulicPiston,
    idTelehandlerForkCarriage,
    idTelehandlerForkPair,
    idTelehandlerOutrigger,
    idTelehandlerHeadlights,
    idTelehandlerRearLights,
    idTelehandlerRoofBeacon,
    idTelehandlerExhaustPipe,
  };

  /// Asset IDs belonging to the Phase 14.1/14.2 Backhoe Loader (used to defer
  /// decoding its modular sprites until Level 6 or Backhoe Loader mode is active).
  static const Set<String> backhoeAssetIds = {
    idBackhoeChassis,
    idBackhoeCounterweight,
    idBackhoeCab,
    idBackhoeFrontMudguard,
    idBackhoeRearMudguard,
    idBackhoeFrontArm,
    idBackhoeFrontBucket,
    idBackhoeRearBoom,
    idBackhoeRearDipper,
    idBackhoeRearBucket,
    idBackhoeStabilizerLeg,
    idBackhoeHeadlights,
    idBackhoeRearLights,
    idBackhoeRoofBeacon,
    idBackhoeExhaustPipe,
    idBackhoeFrontLiftCylinder,
    idBackhoeFrontLiftPiston,
    idBackhoeFrontBucketCylinder,
    idBackhoeFrontBucketPiston,
    idBackhoeRearBoomCylinder,
    idBackhoeRearBoomPiston,
    idBackhoeRearDipperCylinder,
    idBackhoeRearDipperPiston,
    idBackhoeRearBucketCylinder,
    idBackhoeRearBucketPiston,
    idBackhoeStabilizerCylinder,
    idBackhoeStabilizerPiston,
    idBackhoeFrontWheel,
    idBackhoeRearWheel,
    idBackhoeStabilizer,
  };

  /// Asset IDs belonging to Phase 15 Heavy Haul + Lowboy Trailer (deferred
  /// decoding on missions that do not use Heavy Haul).
  static const Set<String> heavyHaulAssetIds = {
    idHeavyHaulChassis,
    idHeavyHaulCab,
    idHeavyHaulWheel,
    idLowboyDeck,
    idLowboyGooseneck,
    idLowboyRamp,
    idLowboyWheel,
  };

  /// Asset IDs belonging to the Phase 16.5.0 Mobile Crane V5 (38 modular PNGs).
  static const Set<String> mobileCraneAssetIds = {
    idCraneV5CarrierChassis,
    idCraneV5DriverCabin,
    idCraneV5CarrierEngineHood,
    idCraneV5CarrierExhaust,
    idCraneV5CarrierFuelTank,
    idCraneV5CarrierLadder,
    idCraneV5CarrierMudguards,
    idCraneV5CarrierStoragePanels,
    idCraneV5WheelAxle1,
    idCraneV5WheelAxle2,
    idCraneV5WheelAxle3,
    idCraneV5WheelAxle4,
    idCraneV5WheelAxle5,
    idCraneV5SlewingPlatform,
    idCraneV5RotatingSuperstructure,
    idCraneV5UpperOperatorCabin,
    idCraneV5Counterweight,
    idCraneV5CounterweightTray,
    idCraneV5SuperstructureHandrail,
    idCraneV5WinchPlatform,
    idCraneV5WinchDrum,
    idCraneV5BoomBase,
    idCraneV5BoomSection1,
    idCraneV5BoomSection2,
    idCraneV5BoomSection3,
    idCraneV5BoomHead,
    idCraneV5BoomTopPulley,
    idCraneV5BoomBottomPulley,
    idCraneV5LuffingCylinderBarrel,
    idCraneV5LuffingPistonRod,
    idCraneV5HydraulicClevisPin,
    idCraneV5CableAttachment,
    idCraneV5HookBlock,
    idCraneV5LiftingHook,
    idCraneV5OutriggerHousing,
    idCraneV5OutriggerBeam,
    idCraneV5OutriggerLeg,
    idCraneV5OutriggerFootpad,
  };

  /// Asset IDs belonging to the Phase 16.6.2 Mobile Crane V6.1.1 (45 modular PNGs).
  static const Set<String> mobileCraneV611AssetIds = {
    idCraneV611WheelAxle1,
    idCraneV611WheelAxle2,
    idCraneV611WheelAxle3,
    idCraneV611WheelAxle4,
    idCraneV611WheelAxle5,
    idCraneV611DriverCabin,
    idCraneV611CarrierExhaust,
    idCraneV611CarrierEngineHood,
    idCraneV611CarrierFuelTank,
    idCraneV611CarrierLadder,
    idCraneV611CarrierStoragePanels,
    idCraneV611CarrierMudguards,
    idCraneV611SlewingPlatform,
    idCraneV611Counterweight,
    idCraneV611RotatingSuperstructure,
    idCraneV611RearRopeGuidePulley,
    idCraneV611RearRopeGuideBracket,
    idCraneV611Handrail,
    idCraneV611WinchDrum,
    idCraneV611WinchPlatform,
    idCraneV611BoomSection1,
    idCraneV611BoomSection2,
    idCraneV611BoomSection3,
    idCraneV611BoomTipPulley,
    idCraneV611BoomLowerPulley,
    idCraneV611BoomHead,
    idCraneV611HydraulicClevisPin,
    idCraneV611CableAttachment,
    idCraneV611HookBlock,
    idCraneV611LiftingHook,
    idCraneV611MidOutriggerHousing,
    idCraneV611MidOutriggerFootpad,
    idCraneV611OutriggerLeg,
    idCraneV611OutriggerFootpad,
    idCraneV611UpperCabGlass,
    idCraneV611LuffingCylinderBarrel,
    idCraneV611LuffingPistonRod,
    idCraneV611CarrierChassis,
    idCraneV611OutriggerHousing,
    idCraneV611RearOutriggerPiston,
    idCraneV611MidOutriggerPiston,
    idCraneV611UpperCabFrame,
    idCraneV611UpperOperatorCabin,
    idCraneV611BoomBase,
    idCraneV611OutriggerBeam,
  };

  /// Asset IDs belonging to Phase 16.6.3.1 Mobile Crane V6.1.2 (45 modular PNGs).
  static const Set<String> mobileCraneV612AssetIds = {
    idCraneV612WheelAxle1,
    idCraneV612WheelAxle2,
    idCraneV612WheelAxle3,
    idCraneV612WheelAxle4,
    idCraneV612WheelAxle5,
    idCraneV612DriverCabin,
    idCraneV612CarrierExhaust,
    idCraneV612CarrierEngineHood,
    idCraneV612CarrierFuelTank,
    idCraneV612CarrierLadder,
    idCraneV612CarrierStoragePanels,
    idCraneV612CarrierMudguards,
    idCraneV612SlewingPlatform,
    idCraneV612Counterweight,
    idCraneV612RotatingSuperstructure,
    idCraneV612RearRopeGuidePulley,
    idCraneV612RearRopeGuideBracket,
    idCraneV612Handrail,
    idCraneV612WinchDrum,
    idCraneV612WinchPlatform,
    idCraneV612BoomSection1,
    idCraneV612BoomSection2,
    idCraneV612BoomSection3,
    idCraneV612BoomTipPulley,
    idCraneV612BoomLowerPulley,
    idCraneV612BoomHead,
    idCraneV612HydraulicClevisPin,
    idCraneV612CableAttachment,
    idCraneV612HookBlock,
    idCraneV612LiftingHook,
    idCraneV612MidOutriggerHousing,
    idCraneV612MidOutriggerFootpad,
    idCraneV612OutriggerLeg,
    idCraneV612OutriggerFootpad,
    idCraneV612UpperCabGlass,
    idCraneV612LuffingCylinderBarrel,
    idCraneV612LuffingPistonRod,
    idCraneV612CarrierChassis,
    idCraneV612OutriggerHousing,
    idCraneV612RearOutriggerPiston,
    idCraneV612MidOutriggerPiston,
    idCraneV612UpperCabFrame,
    idCraneV612UpperOperatorCabin,
    idCraneV612BoomBase,
    idCraneV612OutriggerBeam,
  };

  /// Asset IDs belonging to Phase 16.6.3.2 Mobile Crane V6.1.3 (45 modular PNGs).
  static const Set<String> mobileCraneV613AssetIds = {
    idCraneV613WheelAxle1,
    idCraneV613WheelAxle2,
    idCraneV613WheelAxle3,
    idCraneV613WheelAxle4,
    idCraneV613WheelAxle5,
    idCraneV613DriverCabin,
    idCraneV613CarrierExhaust,
    idCraneV613CarrierEngineHood,
    idCraneV613CarrierFuelTank,
    idCraneV613CarrierLadder,
    idCraneV613CarrierStoragePanels,
    idCraneV613CarrierMudguards,
    idCraneV613SlewingPlatform,
    idCraneV613Counterweight,
    idCraneV613RotatingSuperstructure,
    idCraneV613RearRopeGuidePulley,
    idCraneV613RearRopeGuideBracket,
    idCraneV613Handrail,
    idCraneV613WinchDrum,
    idCraneV613WinchPlatform,
    idCraneV613BoomSection1,
    idCraneV613BoomSection2,
    idCraneV613BoomSection3,
    idCraneV613BoomTipPulley,
    idCraneV613BoomLowerPulley,
    idCraneV613BoomHead,
    idCraneV613HydraulicClevisPin,
    idCraneV613CableAttachment,
    idCraneV613HookBlock,
    idCraneV613LiftingHook,
    idCraneV613MidOutriggerHousing,
    idCraneV613MidOutriggerFootpad,
    idCraneV613OutriggerLeg,
    idCraneV613OutriggerFootpad,
    idCraneV613UpperCabGlass,
    idCraneV613LuffingCylinderBarrel,
    idCraneV613LuffingPistonRod,
    idCraneV613CarrierChassis,
    idCraneV613OutriggerHousing,
    idCraneV613RearOutriggerPiston,
    idCraneV613MidOutriggerPiston,
    idCraneV613UpperCabFrame,
    idCraneV613UpperOperatorCabin,
    idCraneV613BoomBase,
    idCraneV613OutriggerBeam,
  };

  /// Asset IDs belonging to Phase 16.6.3.3 Mobile Crane V6.1.4 (45 modular PNGs).
  static const Set<String> mobileCraneV614AssetIds = {
    idCraneV614WheelAxle1,
    idCraneV614WheelAxle2,
    idCraneV614WheelAxle3,
    idCraneV614WheelAxle4,
    idCraneV614WheelAxle5,
    idCraneV614DriverCabin,
    idCraneV614CarrierExhaust,
    idCraneV614CarrierEngineHood,
    idCraneV614CarrierFuelTank,
    idCraneV614CarrierLadder,
    idCraneV614CarrierStoragePanels,
    idCraneV614CarrierMudguards,
    idCraneV614SlewingPlatform,
    idCraneV614Counterweight,
    idCraneV614RotatingSuperstructure,
    idCraneV614RearRopeGuidePulley,
    idCraneV614RearRopeGuideBracket,
    idCraneV614Handrail,
    idCraneV614WinchDrum,
    idCraneV614WinchPlatform,
    idCraneV614BoomSection1,
    idCraneV614BoomSection2,
    idCraneV614BoomSection3,
    idCraneV614BoomTipPulley,
    idCraneV614BoomLowerPulley,
    idCraneV614BoomHead,
    idCraneV614HydraulicClevisPin,
    idCraneV614CableAttachment,
    idCraneV614HookBlock,
    idCraneV614LiftingHook,
    idCraneV614MidOutriggerHousing,
    idCraneV614MidOutriggerFootpad,
    idCraneV614OutriggerLeg,
    idCraneV614OutriggerFootpad,
    idCraneV614UpperCabGlass,
    idCraneV614LuffingCylinderBarrel,
    idCraneV614LuffingPistonRod,
    idCraneV614CarrierChassis,
    idCraneV614OutriggerHousing,
    idCraneV614RearOutriggerPiston,
    idCraneV614MidOutriggerPiston,
    idCraneV614UpperCabFrame,
    idCraneV614UpperOperatorCabin,
    idCraneV614BoomBase,
    idCraneV614OutriggerBeam,
  };


  /// Asset IDs belonging to Phase 17.8/17.9 Cement Mixer Truck V1.2 (39 modular PNGs).
  static const Set<String> cementMixerV12AssetIds = {
    idCmxChassisFrame,
    idCmxSuspensionTandem,
    idCmxRearBumper,
    idCmxRearLights,
    idCmxFuelTank,
    idCmxAirTanks,
    idCmxBatteryToolbox,
    idCmxRearWheelArches,
    idCmxMidWheelArch,
    idCmxFrontWheelArch,
    idCmxFrontBumper,
    idCmxFrontLights,
    idCmxSideSteps,
    idCmxWheelAxle1,
    idCmxWheelAxle2,
    idCmxWheelAxle3,
    idCmxWheelAxle4,
    idCmxMixingDrum,
    idCmxDrumFrontSupport,
    idCmxDrumDriveMotor,
    idCmxWaterTank,
    idCmxDrumRearSupport,
    idCmxExhaustStack,
    idCmxLoadingHopper,
    idCmxRearFrameAndRailings,
    idCmxChutePivotAssembly,
    idCmxChuteHydraulicPiston,
    idCmxChuteHydraulicBarrel,
    idCmxChuteSupportArm,
    idCmxDischargeChuteMain,
    idCmxDischargeChuteExtension,
    idCmxAccessLadder,
    idCmxCabinBody,
    idCmxCabinInterior,
    idCmxSideWindows,
    idCmxWindshield,
    idCmxCabinDoor,
    idCmxSideMirrors,
    idCmxRoofBeacon,
  };

  /// Asset IDs belonging to Cement Mixer Truck V2 (14 modular components + 12 drum frames).
  static const Set<String> cementMixerV2AssetIds = {
    'cmx_v2_chassis_body',
    'cmx_v2_cabin',
    'cmx_v2_wheel_rear',
    'cmx_v2_wheel_mid',
    'cmx_v2_wheel_front',
    'cmx_v2_drum_master',
    'cmx_v2_internal_blade_1',
    'cmx_v2_internal_blade_2',
    'cmx_v2_rear_support_roller',
    'cmx_v2_front_support_roller',
    'cmx_v2_chute_main',
    'cmx_v2_chute_extension',
    'cmx_v2_chute_hyd_barrel',
    'cmx_v2_chute_hyd_piston',
    'cmx_v2_drum_frame_00',
    'cmx_v2_drum_frame_01',
    'cmx_v2_drum_frame_02',
    'cmx_v2_drum_frame_03',
    'cmx_v2_drum_frame_04',
    'cmx_v2_drum_frame_05',
    'cmx_v2_drum_frame_06',
    'cmx_v2_drum_frame_07',
    'cmx_v2_drum_frame_08',
    'cmx_v2_drum_frame_09',
    'cmx_v2_drum_frame_10',
    'cmx_v2_drum_frame_11',
  };

  final Map<String, GameAssetDefinition> _activeManifest;
  ExcavatorComponentsManifest? _cachedComponentManifest;

  /// Active scene and Stage 13.3 modular excavator component assets.
  static final Map<String, GameAssetDefinition> _defaultManifest = {
    idUndercarriage: const GameAssetDefinition(
      id: idUndercarriage,
      sourceFilename: 'excavator_undercarriage.png',
      targetAssetPath:
          'assets/images/excavator/components/excavator_undercarriage.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1398,
      height: 410,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'undercarriage',
        'sha256':
            '98687383f1f88e363fc54a216843bbf2427e70d9d76384e8c0cfdd48bbb67609',
      },
    ),
    idChassis: const GameAssetDefinition(
      id: idChassis,
      sourceFilename: 'excavator_chassis.png',
      targetAssetPath:
          'assets/images/excavator/components/excavator_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1164,
      height: 220,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'chassis',
        'sha256':
            '08a5bf8d409bec7a1bf9cceb684839fcc3483635cfabb554c7a968abc4953b62',
      },
    ),
    idCabin: const GameAssetDefinition(
      id: idCabin,
      sourceFilename: 'excavator_cabin.png',
      targetAssetPath: 'assets/images/excavator/components/excavator_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1066,
      height: 723,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'cabin',
        'sha256':
            'a355b56b4ec2327b67c6fb263067689ca54df19c75da6e8356aa7799a8546561',
      },
    ),
    idBoom: const GameAssetDefinition(
      id: idBoom,
      sourceFilename: 'excavator_boom.png',
      targetAssetPath: 'assets/images/excavator/components/excavator_boom.png',
      assetType: GameAssetType.excavatorComponent,
      width: 983,
      height: 512,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'boom',
        'sha256':
            '3715620ffb6b6e80c18b4843d331153f3210d30f455d3656a614667407893fd7',
      },
    ),
    idStick: const GameAssetDefinition(
      id: idStick,
      sourceFilename: 'excavator_stick.png',
      targetAssetPath: 'assets/images/excavator/components/excavator_stick.png',
      assetType: GameAssetType.excavatorComponent,
      width: 768,
      height: 367,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'stick',
        'sha256':
            'd2be1113937f576028dbdc3063dc88dca52b9c473139f189c3d4c67d5c906f0a',
      },
    ),
    idBucket: const GameAssetDefinition(
      id: idBucket,
      sourceFilename: 'excavator_bucket.png',
      targetAssetPath:
          'assets/images/excavator/components/excavator_bucket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 448,
      height: 355,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'bucket',
        'sha256':
            'd4da6def8f847db40ac4c1d6401eb7d6582bd226cea3ff095da3c9f7da5f7cdb',
      },
    ),
    idCylinderBarrel: const GameAssetDefinition(
      id: idCylinderBarrel,
      sourceFilename: 'excavator_cylinder_barrel.png',
      targetAssetPath:
          'assets/images/excavator/components/excavator_cylinder_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 620,
      height: 138,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'hydraulic_cylinder',
        'sha256':
            '535e9d7aafda824699863ec3cca25fa95d6cab2f2e86433c8b1587b8a5b70e51',
      },
    ),
    idPistonRod: const GameAssetDefinition(
      id: idPistonRod,
      sourceFilename: 'excavator_piston_rod.png',
      targetAssetPath:
          'assets/images/excavator/components/excavator_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 555,
      height: 73,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'component_type': 'hydraulic_rod',
        'sha256':
            '0b61f3a038ce523cc5ee1a13dbde025fd361915b51d67b7fe3b0c7ce354408da',
      },
    ),
    idDumpTruckChassis: const GameAssetDefinition(
      id: idDumpTruckChassis,
      sourceFilename: 'dump_truck_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/body/dump_truck_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 2192,
      height: 424,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckCab: const GameAssetDefinition(
      id: idDumpTruckCab,
      sourceFilename: 'dump_truck_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/body/dump_truck_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1284,
      height: 1742,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckBed: const GameAssetDefinition(
      id: idDumpTruckBed,
      sourceFilename: 'dump_truck_dump_bed.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/body/dump_truck_dump_bed.png',
      assetType: GameAssetType.excavatorComponent,
      width: 2450,
      height: 899,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckFrontWheel: const GameAssetDefinition(
      id: idDumpTruckFrontWheel,
      sourceFilename: 'dump_truck_front_tyre.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/wheels/dump_truck_front_tyre.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1982,
      height: 1982,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckRearWheel: const GameAssetDefinition(
      id: idDumpTruckRearWheel,
      sourceFilename: 'dump_truck_rear_tyre.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/wheels/dump_truck_rear_tyre.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1982,
      height: 1982,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckHydraulicCylinder: const GameAssetDefinition(
      id: idDumpTruckHydraulicCylinder,
      sourceFilename: 'dump_truck_hoist_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/attachments/dump_truck_hoist_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 417,
      height: 1796,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckTailgate: const GameAssetDefinition(
      id: idDumpTruckTailgate,
      sourceFilename: 'dump_truck_tailgate.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/attachments/dump_truck_tailgate.png',
      assetType: GameAssetType.excavatorComponent,
      width: 753,
      height: 1572,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase12_approved_sprite'},
    ),
    idDumpTruckFrontMudguard: const GameAssetDefinition(
      id: idDumpTruckFrontMudguard,
      sourceFilename: 'dump_truck_front_mudguard.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/details/dump_truck_front_mudguard.png',
      assetType: GameAssetType.excavatorComponent,
      width: 531,
      height: 467,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase12_2_replacement_approved',
        'sha256':
            'd8fc5fa45a9bcd92d0b4c2d51d7bf81af3256ba2563e54491ee9901d968fc505',
      },
    ),
    idDumpTruckRearMudguard: const GameAssetDefinition(
      id: idDumpTruckRearMudguard,
      sourceFilename: 'dump_truck_rear_tandem_mudguard.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/details/dump_truck_rear_tandem_mudguard.png',
      assetType: GameAssetType.excavatorComponent,
      width: 886,
      height: 332,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase12_2_replacement_approved',
        'sha256':
            '116fa9dc59cbffd9b27d970a02c4ddc5a7da9c7478ef52f3162da435cd5538d0',
      },
    ),
    idDumpTruckFuelTank: const GameAssetDefinition(
      id: idDumpTruckFuelTank,
      sourceFilename: 'dump_truck_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/details/dump_truck_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 543,
      height: 309,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase12_2_replacement_approved',
        'sha256':
            '12b8ec2170e9944d306a672bba13e1d611d206e0425688ad29ca03dc91cf6041',
      },
    ),
    idDumpTruckExhaustStack: const GameAssetDefinition(
      id: idDumpTruckExhaustStack,
      sourceFilename: 'dump_truck_exhaust_stack.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/details/dump_truck_exhaust_stack.png',
      assetType: GameAssetType.excavatorComponent,
      width: 187,
      height: 614,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase12_2_replacement_approved',
        'sha256':
            '64440168557f1c0fe1b84bd585d04f3f49f664c073a34270896d4b33197ab633',
      },
    ),
    idDumpTruckSpareTireCarrier: const GameAssetDefinition(
      id: idDumpTruckSpareTireCarrier,
      sourceFilename: 'dump_truck_spare_tire_carrier.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/details/dump_truck_spare_tire_carrier.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1369,
      height: 2151,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase12_4_approved',
        'sha256':
            'c7d5c46a2369040d5ca8496d628a62558e2ebd7c0336b54644427d41f2ffaf50',
      },
    ),
    idDumpTruckUtilityToolbox: const GameAssetDefinition(
      id: idDumpTruckUtilityToolbox,
      sourceFilename: 'dump_truck_utility_toolbox.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/details/dump_truck_utility_toolbox.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1608,
      height: 720,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase12_4_approved',
        'sha256':
            '222381de313bf38ea968f1389cad53f240f850f88900560df5c52dc1a47ed329',
      },
    ),
    // Legacy compatibility record only — NOT used in active Phase 12 Dump Truck assembly.
    idDumpTruckPistonRod: const GameAssetDefinition(
      id: idDumpTruckPistonRod,
      sourceFilename: 'dumptruck_piston_rod.png',
      targetAssetPath:
          'assets/images/vehicles/dump_truck/components/dumptruck_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 89,
      height: 401,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'legacy_superseded_by_hoist_cylinder'},
    ),
    idTelehandlerChassis: const GameAssetDefinition(
      id: idTelehandlerChassis,
      sourceFilename: 'telehandler_main_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/body/telehandler_main_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 791,
      height: 316,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'a49f11855d47bbc5d3a26872bafa01e6096121a35d91498d83638a5db5be3118',
      },
    ),
    idTelehandlerCounterweight: const GameAssetDefinition(
      id: idTelehandlerCounterweight,
      sourceFilename: 'telehandler_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/body/telehandler_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 145,
      height: 217,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '8850c77f1428f84333a7509a780cbee10560128a4083b9079005af31da183ab9',
      },
    ),
    idTelehandlerCab: const GameAssetDefinition(
      id: idTelehandlerCab,
      sourceFilename: 'telehandler_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/cabin/telehandler_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 327,
      height: 343,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '32a4dba251a45de4bd89ec0f94019ba6ebe7006d589378298ce8148117549fb5',
      },
    ),
    idTelehandlerFrontWheel: const GameAssetDefinition(
      id: idTelehandlerFrontWheel,
      sourceFilename: 'telehandler_wheel_movement_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/wheels/telehandler_wheel_movement_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 219,
      height: 220,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'c48e56e9c0f07f447b100bff52f1a952e5fd72ff7769aca2900d22dc05e7d04c',
      },
    ),
    idTelehandlerRearWheel: const GameAssetDefinition(
      id: idTelehandlerRearWheel,
      sourceFilename: 'telehandler_wheel_movement_cutout_02.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/wheels/telehandler_wheel_movement_cutout_02.png',
      assetType: GameAssetType.excavatorComponent,
      width: 219,
      height: 220,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '786e8a5404fbb46613e5e18f167c6330e602dbb8d1f118ec8feb56f6f95c7448',
      },
    ),
    idTelehandlerFrontMudguard: const GameAssetDefinition(
      id: idTelehandlerFrontMudguard,
      sourceFilename: 'telehandler_front_mudguard.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/mudguards/telehandler_front_mudguard.png',
      assetType: GameAssetType.excavatorComponent,
      width: 199,
      height: 78,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'e2d7d673c74a656044476ef6f0f55d3e0fd523e947a28515a58a9a6a799e96af',
      },
    ),
    idTelehandlerRearMudguard: const GameAssetDefinition(
      id: idTelehandlerRearMudguard,
      sourceFilename: 'telehandler_rear_mudguard.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/mudguards/telehandler_rear_mudguard.png',
      assetType: GameAssetType.excavatorComponent,
      width: 222,
      height: 91,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'bc0c718601afa98a5313ed653267cc64485ff6a994d14d34e6057f4f0f108b7e',
      },
    ),
    idTelehandlerBoomBase: const GameAssetDefinition(
      id: idTelehandlerBoomBase,
      sourceFilename: 'telehandler_boom_base.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/boom/telehandler_boom_base.png',
      assetType: GameAssetType.excavatorComponent,
      width: 681,
      height: 114,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '041d86e054cf112fc9ff537cfc5df83426fdf66de82ccbe7b83b9c2f2dde0006',
      },
    ),
    idTelehandlerBoomInner: const GameAssetDefinition(
      id: idTelehandlerBoomInner,
      sourceFilename: 'telehandler_boom_inner.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/boom/telehandler_boom_inner.png',
      assetType: GameAssetType.excavatorComponent,
      width: 670,
      height: 78,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '0acafc0890b5dc8e81722d17458f1e68bbb7150bbc73eda7d79fad3753cd946a',
      },
    ),
    idTelehandlerBoomHeadCoupler: const GameAssetDefinition(
      id: idTelehandlerBoomHeadCoupler,
      sourceFilename: 'telehandler_boom_head_coupler.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/boom/telehandler_boom_head_coupler.png',
      assetType: GameAssetType.excavatorComponent,
      width: 144,
      height: 246,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'd038cb62e7f58fe1952e73f66a7b8640581c1bfd642731ee9bfd786521931928',
      },
    ),
    idTelehandlerBoomHydraulicCylinder: const GameAssetDefinition(
      id: idTelehandlerBoomHydraulicCylinder,
      sourceFilename: 'telehandler_boom_hydraulic_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/hydraulics/telehandler_boom_hydraulic_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 232,
      height: 59,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '229dc85040a57b84c782e053c5f6c4f301a9cf1cc8f2e5ffb503a9efc800c24f',
      },
    ),
    idTelehandlerBoomHydraulicPiston: const GameAssetDefinition(
      id: idTelehandlerBoomHydraulicPiston,
      sourceFilename: 'telehandler_boom_hydraulic_piston.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/hydraulics/telehandler_boom_hydraulic_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 174,
      height: 43,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '0a08e622d36365d00c7848ba2e037a08db67df5c58f808293ba7da9d5a7fcc51',
      },
    ),
    idTelehandlerForkCarriage: const GameAssetDefinition(
      id: idTelehandlerForkCarriage,
      sourceFilename: 'telehandler_fork_carriage.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/attachments/telehandler_fork_carriage.png',
      assetType: GameAssetType.excavatorComponent,
      width: 100,
      height: 131,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '47caa0e2d3cceefab2b64971e4e4acf2102e4d96cfede78cf05b2084e2cf9b39',
      },
    ),
    idTelehandlerForkPair: const GameAssetDefinition(
      id: idTelehandlerForkPair,
      sourceFilename: 'telehandler_fork_pair.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/attachments/telehandler_fork_pair.png',
      assetType: GameAssetType.excavatorComponent,
      width: 224,
      height: 141,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'd589544fa27ac3749e7a86e85c052688861c8314cc7979e50a7149e6fdf24911',
      },
    ),
    idTelehandlerOutrigger: const GameAssetDefinition(
      id: idTelehandlerOutrigger,
      sourceFilename: 'telehandler_outrigger.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/attachments/telehandler_outrigger.png',
      assetType: GameAssetType.excavatorComponent,
      width: 76,
      height: 131,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '28798819f3c8fa129da49c3c6345c3e5821545f9fe3510b37c1e2f7d592afd1d',
      },
    ),
    idTelehandlerHeadlights: const GameAssetDefinition(
      id: idTelehandlerHeadlights,
      sourceFilename: 'telehandler_headlights.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/details/telehandler_headlights.png',
      assetType: GameAssetType.excavatorComponent,
      width: 100,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '89be022c7899fafac16677c49a76fe437685f6ef4887a65b6431e0347a827467',
      },
    ),
    idTelehandlerRearLights: const GameAssetDefinition(
      id: idTelehandlerRearLights,
      sourceFilename: 'telehandler_rear_lights.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/details/telehandler_rear_lights.png',
      assetType: GameAssetType.excavatorComponent,
      width: 80,
      height: 156,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            'cb49316e2486298f463d4e8c34d1c859d9f0edf6db08a81eb7f84da34c249786',
      },
    ),
    idTelehandlerRoofBeacon: const GameAssetDefinition(
      id: idTelehandlerRoofBeacon,
      sourceFilename: 'telehandler_roof_beacon.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/details/telehandler_roof_beacon.png',
      assetType: GameAssetType.excavatorComponent,
      width: 85,
      height: 88,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '77bf8f81d67f24b75e14f8914fedf4affa805ac3ea0805a8434b100e35253c3e',
      },
    ),
    idTelehandlerExhaustPipe: const GameAssetDefinition(
      id: idTelehandlerExhaustPipe,
      sourceFilename: 'telehandler_exhaust_pipe.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/details/telehandler_exhaust_pipe.png',
      assetType: GameAssetType.excavatorComponent,
      width: 45,
      height: 160,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'phase13_1_approved_sprite',
        'sha256':
            '6b7afe02a2d4c09efacd20428eac6fdecf25633a22515024aa5c24a9b916b0df',
      },
    ),
    idBackhoeChassis: const GameAssetDefinition(
      id: idBackhoeChassis,
      sourceFilename: 'backhoe_loader_main_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/body/backhoe_loader_main_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1287,
      height: 380,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '96f4c7768717fcd45932f9ceaea8ed195ef8e6a9f67a442c924bf55289b33369'},
    ),
    idBackhoeCounterweight: const GameAssetDefinition(
      id: idBackhoeCounterweight,
      sourceFilename: 'backhoe_loader_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/body/backhoe_loader_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 116,
      height: 138,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'f0db1f3f15117cdfcf0c36e20f7b15f713d18b3c6203e2f8994aa5a2f17e7c5b'},
    ),
    idBackhoeCab: const GameAssetDefinition(
      id: idBackhoeCab,
      sourceFilename: 'backhoe_loader_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/cabin/backhoe_loader_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 509,
      height: 426,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '73cd3510eba25f4fafc857476af48fd6c4a75f4ed7886a5f43907d352332e7ce'},
    ),
    idBackhoeFrontMudguard: const GameAssetDefinition(
      id: idBackhoeFrontMudguard,
      sourceFilename: 'backhoe_loader_front_mudguard.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/mudguards/backhoe_loader_front_mudguard.png',
      assetType: GameAssetType.excavatorComponent,
      width: 362,
      height: 225,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'e5440e79760d93bfa61018ec6e392ab85198d45b0c6e4e7c4db84298be28b9b6'},
    ),
    idBackhoeRearMudguard: const GameAssetDefinition(
      id: idBackhoeRearMudguard,
      sourceFilename: 'backhoe_loader_rear_mudguard.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/mudguards/backhoe_loader_rear_mudguard.png',
      assetType: GameAssetType.excavatorComponent,
      width: 488,
      height: 294,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '93c615326afc9f5af15c317eefb3dea167dcc4c5c5518befcf99b0a939ceb6e6'},
    ),
    idBackhoeFrontArm: const GameAssetDefinition(
      id: idBackhoeFrontArm,
      sourceFilename: 'backhoe_loader_front_loader_arm.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/front_loader/backhoe_loader_front_loader_arm.png',
      assetType: GameAssetType.excavatorComponent,
      width: 642,
      height: 390,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '97e58d6558e4b6d9c452d90c63178e67f5050acaec6703b1df050f6109f047e5'},
    ),
    idBackhoeFrontBucket: const GameAssetDefinition(
      id: idBackhoeFrontBucket,
      sourceFilename: 'backhoe_loader_front_loader_bucket.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/front_loader/backhoe_loader_front_loader_bucket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 404,
      height: 246,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '296e302a2f9bde1e1075abcc550f217ff3b18b899e5194ef3885897222b34ac8'},
    ),
    idBackhoeRearBoom: const GameAssetDefinition(
      id: idBackhoeRearBoom,
      sourceFilename: 'backhoe_loader_rear_boom.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/rear_excavator/backhoe_loader_rear_boom.png',
      assetType: GameAssetType.excavatorComponent,
      width: 292,
      height: 531,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '3216e2cec6b4c519b231f4e78cb6392064cbaaa5ebef295b4fff343df62a9fcd'},
    ),
    idBackhoeRearDipper: const GameAssetDefinition(
      id: idBackhoeRearDipper,
      sourceFilename: 'backhoe_loader_rear_dipper.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/rear_excavator/backhoe_loader_rear_dipper.png',
      assetType: GameAssetType.excavatorComponent,
      width: 226,
      height: 513,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'e690f2b4d4e821a0003bd1489314701580801c3a99f7179c5d7236e1da5ea635'},
    ),
    idBackhoeRearBucket: const GameAssetDefinition(
      id: idBackhoeRearBucket,
      sourceFilename: 'backhoe_loader_rear_bucket.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/rear_excavator/backhoe_loader_rear_bucket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 282,
      height: 290,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '9e536d67887eb01aeb76179ddf2fd104965d00a9877d9f163d98a7df8ec10664'},
    ),
    idBackhoeStabilizerLeg: const GameAssetDefinition(
      id: idBackhoeStabilizerLeg,
      sourceFilename: 'backhoe_loader_stabilizer_leg.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/stabilizers/backhoe_loader_stabilizer_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 198,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'e99e17d9c41e3c2e52bda9182fb7cc9674212f7f4ff2100c52fcb0b266a6c93c'},
    ),
    idBackhoeHeadlights: const GameAssetDefinition(
      id: idBackhoeHeadlights,
      sourceFilename: 'backhoe_loader_headlights.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/details/backhoe_loader_headlights.png',
      assetType: GameAssetType.excavatorComponent,
      width: 74,
      height: 82,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'aa8ef5fb742974ac428545581a49a9bbce55bb1d246f14bcd52f822686d8df79'},
    ),
    idBackhoeRearLights: const GameAssetDefinition(
      id: idBackhoeRearLights,
      sourceFilename: 'backhoe_loader_rear_lights.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/details/backhoe_loader_rear_lights.png',
      assetType: GameAssetType.excavatorComponent,
      width: 64,
      height: 102,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'd1d69c06ad7dbebdedb68b68d132a02bae365faa10084357a8afcfe0888e2102'},
    ),
    idBackhoeRoofBeacon: const GameAssetDefinition(
      id: idBackhoeRoofBeacon,
      sourceFilename: 'backhoe_loader_roof_beacon.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/details/backhoe_loader_roof_beacon.png',
      assetType: GameAssetType.excavatorComponent,
      width: 84,
      height: 93,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'faebca094a7ff2df021df3816ac81c4096e885365de0b1e1b145da4d8b5a988b'},
    ),
    idBackhoeExhaustPipe: const GameAssetDefinition(
      id: idBackhoeExhaustPipe,
      sourceFilename: 'backhoe_loader_exhaust_pipe.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/details/backhoe_loader_exhaust_pipe.png',
      assetType: GameAssetType.excavatorComponent,
      width: 98,
      height: 268,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '0790305fff089d396dd092fcff9414aedb1650467f1af618b3ebdebd8debde3b'},
    ),
    idBackhoeFrontLiftCylinder: const GameAssetDefinition(
      id: idBackhoeFrontLiftCylinder,
      sourceFilename: 'backhoe_loader_front_lift_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_front_lift_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 261,
      height: 64,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '7c9e3762486c7eb27a354b0246b702a0f64c698ef9e05123022b2e8f3d0057fb'},
    ),
    idBackhoeFrontLiftPiston: const GameAssetDefinition(
      id: idBackhoeFrontLiftPiston,
      sourceFilename: 'backhoe_loader_front_lift_piston.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_front_lift_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 285,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '87684714d1291491cd8a3b0b1517b9d8817a1cbb6e41f34eec339070b8c8dcd5'},
    ),
    idBackhoeFrontBucketCylinder: const GameAssetDefinition(
      id: idBackhoeFrontBucketCylinder,
      sourceFilename: 'backhoe_loader_front_bucket_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_front_bucket_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 295,
      height: 60,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '742aee65c412356eebb3e81891a0842916d4645a71bb343029f2b391554488a6'},
    ),
    idBackhoeFrontBucketPiston: const GameAssetDefinition(
      id: idBackhoeFrontBucketPiston,
      sourceFilename: 'backhoe_loader_front_bucket_piston.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_front_bucket_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 299,
      height: 48,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '92daadcab45d45c902cc85f085238c7cb4bc5640806ee106cec5c9b8a29817a6'},
    ),
    idBackhoeRearBoomCylinder: const GameAssetDefinition(
      id: idBackhoeRearBoomCylinder,
      sourceFilename: 'backhoe_loader_rear_boom_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_rear_boom_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 221,
      height: 64,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '3f6cc0f112e17169f921fc5cd8c7454c7f96888a3f5a37e8f1b0431b3ad15ebe'},
    ),
    idBackhoeRearBoomPiston: const GameAssetDefinition(
      id: idBackhoeRearBoomPiston,
      sourceFilename: 'backhoe_loader_rear_boom_piston.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_rear_boom_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 260,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '61b40bed4da5e36f7d6b25674263d69c63d03b4462ab56062bd6f2a6e90c3c13'},
    ),
    idBackhoeRearDipperCylinder: const GameAssetDefinition(
      id: idBackhoeRearDipperCylinder,
      sourceFilename: 'backhoe_loader_rear_dipper_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_rear_dipper_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 220,
      height: 63,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'd87d3dcfb992478fc7639bd9e1e371216c79081bdfa91f63033debb19c0be9ad'},
    ),
    idBackhoeRearDipperPiston: const GameAssetDefinition(
      id: idBackhoeRearDipperPiston,
      sourceFilename: 'backhoe_loader_rear_dipper_piston.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_rear_dipper_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '8ee200d322cf66ee7f3679604f3040f0084d3c6864887fd56b9ba42f8f4a0427'},
    ),
    idBackhoeRearBucketCylinder: const GameAssetDefinition(
      id: idBackhoeRearBucketCylinder,
      sourceFilename: 'backhoe_loader_rear_bucket_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_rear_bucket_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 209,
      height: 60,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '110098df2dfce53a3bd1a1b2d6bd45685a8e846cc56c25a25768097c52bd91bd'},
    ),
    idBackhoeRearBucketPiston: const GameAssetDefinition(
      id: idBackhoeRearBucketPiston,
      sourceFilename: 'backhoe_loader_rear_bucket_piston.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/hydraulics/backhoe_loader_rear_bucket_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 249,
      height: 48,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '0120fb723775cbaa0e4c6bbb4f4001d9e571b0d57ddff6e9d1df487fe5fa7f74'},
    ),
    idBackhoeStabilizerCylinder: const GameAssetDefinition(
      id: idBackhoeStabilizerCylinder,
      sourceFilename: 'backhoe_loader_stabilizer_cylinder.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/stabilizers/backhoe_loader_stabilizer_cylinder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 202,
      height: 58,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'ba1d8b826e2431302f64f2b838808c1f2d14a5592e3779267a739bf346755a31'},
    ),
    idBackhoeStabilizerPiston: const GameAssetDefinition(
      id: idBackhoeStabilizerPiston,
      sourceFilename: 'backhoe_loader_stabilizer_piston.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/stabilizers/backhoe_loader_stabilizer_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 239,
      height: 48,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'dde1e892371925f03fc84a0b5c41cfce5ac1a1d9b0bd010fc2f306141566a450'},
    ),
    idBackhoeFrontWheel: const GameAssetDefinition(
      id: idBackhoeFrontWheel,
      sourceFilename: 'backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_08.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/wheels/backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_08.png',
      assetType: GameAssetType.excavatorComponent,
      width: 285,
      height: 285,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '8102ebfc690a6d8e64331b13f0e16930e51a3ad23a2d2562725123801de825d6'},
    ),
    idBackhoeRearWheel: const GameAssetDefinition(
      id: idBackhoeRearWheel,
      sourceFilename: 'backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/wheels/backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 378,
      height: 377,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': '00887693645852d2cfa54141f683575057d7220fe96e0313987028ebfb749962'},
    ),
    idBackhoeStabilizer: const GameAssetDefinition(
      id: idBackhoeStabilizer,
      sourceFilename: 'backhoe_loader_stabilizer_leg.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/stabilizers/backhoe_loader_stabilizer_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 198,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'phase14_1_approved_sprite', 'sha256': 'e99e17d9c41e3c2e52bda9182fb7cc9674212f7f4ff2100c52fcb0b266a6c93c'},
    ),
    idHeavyHaulChassis: const GameAssetDefinition(
      id: idHeavyHaulChassis,
      sourceFilename:
          'lowboy_trailer_heavy_haul_truck_chassis_and_structural_frame_system_cutout_04.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_haul_truck_chassis_and_structural_frame_system_cutout_04.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 64,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idHeavyHaulCab: const GameAssetDefinition(
      id: idHeavyHaulCab,
      sourceFilename:
          'lowboy_trailer_heavy_haul_truck_cabin_and_driver_system_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_haul_truck_cabin_and_driver_system_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 352,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idHeavyHaulWheel: const GameAssetDefinition(
      id: idHeavyHaulWheel,
      sourceFilename:
          'lowboy_trailer_heavy_haul_tractor_truck_wheel_brake_suspension_axle_differential_steering_linkage_and_fifth_wheel_components_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_haul_tractor_truck_wheel_brake_suspension_axle_differential_steering_linkage_and_fifth_wheel_components_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 284,
      height: 285,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idLowboyDeck: const GameAssetDefinition(
      id: idLowboyDeck,
      sourceFilename:
          'lowboy_trailer_heavy_duty_lowboy_trailer_structural_frame_and_deck_system_cutout_10.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_duty_lowboy_trailer_structural_frame_and_deck_system_cutout_10.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 61,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idLowboyGooseneck: const GameAssetDefinition(
      id: idLowboyGooseneck,
      sourceFilename:
          'lowboy_trailer_heavy_duty_lowboy_trailer_structural_frame_and_deck_system_cutout_13.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_duty_lowboy_trailer_structural_frame_and_deck_system_cutout_13.png',
      assetType: GameAssetType.excavatorComponent,
      width: 413,
      height: 238,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idLowboyRamp: const GameAssetDefinition(
      id: idLowboyRamp,
      sourceFilename:
          'lowboy_trailer_heavy_duty_lowboy_trailer_hydraulic_loading_ramp_system_cutout_12.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_duty_lowboy_trailer_hydraulic_loading_ramp_system_cutout_12.png',
      assetType: GameAssetType.excavatorComponent,
      width: 257,
      height: 66,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idLowboyWheel: const GameAssetDefinition(
      id: idLowboyWheel,
      sourceFilename:
          'lowboy_trailer_heavy_duty_lowboy_trailer_axle_and_wheel_system_1_cutout_09.png',
      targetAssetPath:
          'assets/images/vehicles/lowboy_trailer/components/lowboy_trailer_heavy_duty_lowboy_trailer_axle_and_wheel_system_1_cutout_09.png',
      assetType: GameAssetType.excavatorComponent,
      width: 263,
      height: 262,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneV5CarrierChassis: const GameAssetDefinition(
      id: idCraneV5CarrierChassis,
      sourceFilename: 'v5_carrier_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 2082,
      height: 319,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'f3f31ebff0989d99f331b3e0312dededc4487c99e97f4f2dd953376ed16f0b8b',
      },
    ),
    idCraneV5DriverCabin: const GameAssetDefinition(
      id: idCraneV5DriverCabin,
      sourceFilename: 'v5_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 361,
      height: 466,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '2bc49b971c615a67495c0b7d621192f86334414cdf01bbe63fa083c8df1a79c1',
      },
    ),
    idCraneV5CarrierEngineHood: const GameAssetDefinition(
      id: idCraneV5CarrierEngineHood,
      sourceFilename: 'v5_carrier_engine_hood.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_engine_hood.png',
      assetType: GameAssetType.excavatorComponent,
      width: 499,
      height: 175,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'c93331f23b4a2eea7721dd50c2766cc53e9f4d4bd791c7ade0a9dcc99f7561ba',
      },
    ),
    idCraneV5CarrierExhaust: const GameAssetDefinition(
      id: idCraneV5CarrierExhaust,
      sourceFilename: 'v5_carrier_exhaust.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_exhaust.png',
      assetType: GameAssetType.excavatorComponent,
      width: 176,
      height: 101,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'f4425047ae3c1ec2a8254e0e28f987b270723107191f67d277c91a1c598ac243',
      },
    ),
    idCraneV5CarrierFuelTank: const GameAssetDefinition(
      id: idCraneV5CarrierFuelTank,
      sourceFilename: 'v5_carrier_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 172,
      height: 146,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '7c4c13ef45820643e6f5a34f8d05e700058dfee356e83718b4f709c94a1d88e6',
      },
    ),
    idCraneV5CarrierLadder: const GameAssetDefinition(
      id: idCraneV5CarrierLadder,
      sourceFilename: 'v5_carrier_ladder.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_ladder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 92,
      height: 266,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '30f3b61fdd2bab088e0f5b050f944f2dba317aeb456b3dd6bcd59ccbf8cf9416',
      },
    ),
    idCraneV5CarrierMudguards: const GameAssetDefinition(
      id: idCraneV5CarrierMudguards,
      sourceFilename: 'v5_carrier_mudguards.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_mudguards.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1474,
      height: 123,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '773dd9c1ddebb4d85938960fd80f30d4cef7020853d6c6ad61c3bb8474b37e0d',
      },
    ),
    idCraneV5CarrierStoragePanels: const GameAssetDefinition(
      id: idCraneV5CarrierStoragePanels,
      sourceFilename: 'v5_carrier_storage_panels.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_carrier_storage_panels.png',
      assetType: GameAssetType.excavatorComponent,
      width: 77,
      height: 117,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'f7ada4d0ed6542cc3160ea518f30a0dacb1f032e611408231ae68582bc7d42e7',
      },
    ),
    idCraneV5WheelAxle1: const GameAssetDefinition(
      id: idCraneV5WheelAxle1,
      sourceFilename: 'v5_wheel_axle_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_wheel_axle_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 266,
      height: 266,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'ecaaf6012c292bffede9689ea778238bc185bcce42fd9d6ad68e7d3f378348aa',
      },
    ),
    idCraneV5WheelAxle2: const GameAssetDefinition(
      id: idCraneV5WheelAxle2,
      sourceFilename: 'v5_wheel_axle_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_wheel_axle_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 266,
      height: 266,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'ec06df083bd5991008c20c14459c2220f10135a81cb11698c534cfe54161039d',
      },
    ),
    idCraneV5WheelAxle3: const GameAssetDefinition(
      id: idCraneV5WheelAxle3,
      sourceFilename: 'v5_wheel_axle_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_wheel_axle_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 266,
      height: 266,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'c81df67cefc9cbd61b69da1a1450ec6dd3284ab46c376d790a1cae67877f97c4',
      },
    ),
    idCraneV5WheelAxle4: const GameAssetDefinition(
      id: idCraneV5WheelAxle4,
      sourceFilename: 'v5_wheel_axle_4.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_wheel_axle_4.png',
      assetType: GameAssetType.excavatorComponent,
      width: 266,
      height: 266,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'd2c2b6b903a562d3602b95cd3a7e8290e5ef56fee2dcf45008a5e59eda90ae57',
      },
    ),
    idCraneV5WheelAxle5: const GameAssetDefinition(
      id: idCraneV5WheelAxle5,
      sourceFilename: 'v5_wheel_axle_5.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_wheel_axle_5.png',
      assetType: GameAssetType.excavatorComponent,
      width: 266,
      height: 266,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '3fb28e1711adacf31a7059decde5c731135ec817f09e2a0dd4fadb918b0e3343',
      },
    ),
    idCraneV5SlewingPlatform: const GameAssetDefinition(
      id: idCraneV5SlewingPlatform,
      sourceFilename: 'v5_slewing_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_slewing_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 400,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '3c80a26c2ae097a193ae97a4f998971e3b15896c761beaf25262fea42c9ec504',
      },
    ),
    idCraneV5RotatingSuperstructure: const GameAssetDefinition(
      id: idCraneV5RotatingSuperstructure,
      sourceFilename: 'v5_rotating_superstructure.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_rotating_superstructure.png',
      assetType: GameAssetType.excavatorComponent,
      width: 730,
      height: 385,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'c46612a35546bf1c680b848fa1f3955a0b7065a0d2867b87ab49606dcfbb4fc8',
      },
    ),
    idCraneV5UpperOperatorCabin: const GameAssetDefinition(
      id: idCraneV5UpperOperatorCabin,
      sourceFilename: 'v5_upper_operator_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_upper_operator_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 378,
      height: 329,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '75e54222e020d92df9f1e8f018d38a29798431d43119e1090e6b34b8a34d8fd9',
      },
    ),
    idCraneV5Counterweight: const GameAssetDefinition(
      id: idCraneV5Counterweight,
      sourceFilename: 'v5_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 277,
      height: 201,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '83a632e0096bfb3ef1946c7a3581b5814d90ccebf22df59affe71cdb4503ccf3',
      },
    ),
    idCraneV5CounterweightTray: const GameAssetDefinition(
      id: idCraneV5CounterweightTray,
      sourceFilename: 'v5_counterweight_tray.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_counterweight_tray.png',
      assetType: GameAssetType.excavatorComponent,
      width: 347,
      height: 85,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'f79138ec55e7394e6bc302a76e7f8708a87773fb66c2ea6593c31fae2123c4a6',
      },
    ),
    idCraneV5SuperstructureHandrail: const GameAssetDefinition(
      id: idCraneV5SuperstructureHandrail,
      sourceFilename: 'v5_superstructure_handrail.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_superstructure_handrail.png',
      assetType: GameAssetType.excavatorComponent,
      width: 395,
      height: 141,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '655571ff52c76aaa83f4e9ec6c92fcadee7210ff3216c1046c25d520c91f6270',
      },
    ),
    idCraneV5WinchPlatform: const GameAssetDefinition(
      id: idCraneV5WinchPlatform,
      sourceFilename: 'v5_winch_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_winch_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 204,
      height: 22,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'f66ec348dc26b6ba84e568207f46e50a13e203572b72c03912c8bb71d725daf5',
      },
    ),
    idCraneV5WinchDrum: const GameAssetDefinition(
      id: idCraneV5WinchDrum,
      sourceFilename: 'v5_winch_drum.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_winch_drum.png',
      assetType: GameAssetType.excavatorComponent,
      width: 165,
      height: 56,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '835ab6c19b62270383acc48fb88af85ea5fc234964a1c480c4a6e2cf803e8c03',
      },
    ),
    idCraneV5BoomBase: const GameAssetDefinition(
      id: idCraneV5BoomBase,
      sourceFilename: 'v5_boom_base.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_base.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1582,
      height: 277,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'c66be53dd72d1c7cbd97d51b5fd86d456e1ae52809f9800afa19356c9b143a71',
      },
    ),
    idCraneV5BoomSection1: const GameAssetDefinition(
      id: idCraneV5BoomSection1,
      sourceFilename: 'v5_boom_section_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_section_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 316,
      height: 246,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '7f6f37b2e0bf1a8e4d7eb0d79548628215809141642c0b4303892bd05f7d85f4',
      },
    ),
    idCraneV5BoomSection2: const GameAssetDefinition(
      id: idCraneV5BoomSection2,
      sourceFilename: 'v5_boom_section_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_section_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 256,
      height: 233,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '415720c957851d7e330cab621ace8341dfcf7285cf206de9e418259f4d6d2faf',
      },
    ),
    idCraneV5BoomSection3: const GameAssetDefinition(
      id: idCraneV5BoomSection3,
      sourceFilename: 'v5_boom_section_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_section_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 214,
      height: 222,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '7aba1746f4da6a6183e013b9921801b5b2ca99de3efdbbd530cc3219ae8655a6',
      },
    ),
    idCraneV5BoomHead: const GameAssetDefinition(
      id: idCraneV5BoomHead,
      sourceFilename: 'v5_boom_head.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_head.png',
      assetType: GameAssetType.excavatorComponent,
      width: 115,
      height: 293,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '2f75b9b48608ed7ad49902704dda7651213cf84f055a54fb5f7380ed452ca8fc',
      },
    ),
    idCraneV5BoomTopPulley: const GameAssetDefinition(
      id: idCraneV5BoomTopPulley,
      sourceFilename: 'v5_boom_top_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_top_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 66,
      height: 66,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '695004a065c47e2eb09f9f998437a6d5dea90689a8e950b1221ed7bf11949f26',
      },
    ),
    idCraneV5BoomBottomPulley: const GameAssetDefinition(
      id: idCraneV5BoomBottomPulley,
      sourceFilename: 'v5_boom_bottom_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_boom_bottom_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 74,
      height: 74,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '3b123a274c5a4f20cdfe22ad9e904b0bec0f9ae373593b56aa5eaa5caf40daa7',
      },
    ),
    idCraneV5LuffingCylinderBarrel: const GameAssetDefinition(
      id: idCraneV5LuffingCylinderBarrel,
      sourceFilename: 'v5_luffing_cylinder_barrel.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_luffing_cylinder_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 274,
      height: 85,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'baf27b75fd38bc4f48fb4d12f024e9e523ba57b608f2d35d8789b48f935498ba',
      },
    ),
    idCraneV5LuffingPistonRod: const GameAssetDefinition(
      id: idCraneV5LuffingPistonRod,
      sourceFilename: 'v5_luffing_piston_rod.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_luffing_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 236,
      height: 48,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '89ddd3ccb4860257991474dc188245e4698924ab71c870730506375b689d5944',
      },
    ),
    idCraneV5HydraulicClevisPin: const GameAssetDefinition(
      id: idCraneV5HydraulicClevisPin,
      sourceFilename: 'v5_hydraulic_clevis_pin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_hydraulic_clevis_pin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 67,
      height: 69,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '9c98cef86de0cc5c144d5f9e4753c41c162f133400e64240b5dad7c385ac872e',
      },
    ),
    idCraneV5CableAttachment: const GameAssetDefinition(
      id: idCraneV5CableAttachment,
      sourceFilename: 'v5_cable_attachment.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_cable_attachment.png',
      assetType: GameAssetType.excavatorComponent,
      width: 82,
      height: 38,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '735764d27c2d5fe4d0098839d39d71cb0d025d5f54d83957ec988032de4bdfb4',
      },
    ),
    idCraneV5HookBlock: const GameAssetDefinition(
      id: idCraneV5HookBlock,
      sourceFilename: 'v5_hook_block.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_hook_block.png',
      assetType: GameAssetType.excavatorComponent,
      width: 125,
      height: 171,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '414925c7f9a69fee23c9837a135c0deb2d321a3d1fd4bc93e3a5cf26383038ce',
      },
    ),
    idCraneV5LiftingHook: const GameAssetDefinition(
      id: idCraneV5LiftingHook,
      sourceFilename: 'v5_lifting_hook.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_lifting_hook.png',
      assetType: GameAssetType.excavatorComponent,
      width: 74,
      height: 118,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'd54e471c0244a3d6f0ca49cbbb5583dece267a88063837bfce8ce58d4bb62cd7',
      },
    ),
    idCraneV5OutriggerHousing: const GameAssetDefinition(
      id: idCraneV5OutriggerHousing,
      sourceFilename: 'v5_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 192,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'c01559cea60f402cc960c16a46fe97d00acef2c1e22ada8282b5627a4915cf73',
      },
    ),
    idCraneV5OutriggerBeam: const GameAssetDefinition(
      id: idCraneV5OutriggerBeam,
      sourceFilename: 'v5_outrigger_beam.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_outrigger_beam.png',
      assetType: GameAssetType.excavatorComponent,
      width: 249,
      height: 92,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'ecffc07c5380ce680598c3a14955b0f6c6b517ac9616b78fff9a9b3b4ff03338',
      },
    ),
    idCraneV5OutriggerLeg: const GameAssetDefinition(
      id: idCraneV5OutriggerLeg,
      sourceFilename: 'v5_outrigger_leg.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_outrigger_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 71,
      height: 232,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            'a44807e6acd946c9ef1ef86056653772fe89c6a411d3205e482748f9810c3806',
      },
    ),
    idCraneV5OutriggerFootpad: const GameAssetDefinition(
      id: idCraneV5OutriggerFootpad,
      sourceFilename: 'v5_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v5/components/v5_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 102,
      height: 42,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v5_approved_sprite',
        'sha256':
            '1de793355dfcf6178b034283d527e43536315f67e49bba81bc439ac7b0c723cc',
      },
    ),
    idCraneV611WheelAxle1: const GameAssetDefinition(
      id: idCraneV611WheelAxle1,
      sourceFilename: 'v6_1_1_wheel_axle_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_wheel_axle_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '6c37a9983b4bedc015a3619621e9bb798a494a5ff647d65e2c5b9c483cfc142f',
      },
    ),
    idCraneV611WheelAxle2: const GameAssetDefinition(
      id: idCraneV611WheelAxle2,
      sourceFilename: 'v6_1_1_wheel_axle_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_wheel_axle_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '47ef16a86cfa12809d9b874b436a89e05da710608e73a0ea838fde3f461e45cc',
      },
    ),
    idCraneV611WheelAxle3: const GameAssetDefinition(
      id: idCraneV611WheelAxle3,
      sourceFilename: 'v6_1_1_wheel_axle_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_wheel_axle_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '1392d96d3316669115c508298d5b739a05edee6485fc5ddc8f3219d2241d19a5',
      },
    ),
    idCraneV611WheelAxle4: const GameAssetDefinition(
      id: idCraneV611WheelAxle4,
      sourceFilename: 'v6_1_1_wheel_axle_4.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_wheel_axle_4.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '13f5864ad996501e1c1672e0869c154c16f59a81ac03c619231184f707bdefcb',
      },
    ),
    idCraneV611WheelAxle5: const GameAssetDefinition(
      id: idCraneV611WheelAxle5,
      sourceFilename: 'v6_1_1_wheel_axle_5.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_wheel_axle_5.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'bd778c74f2ffd9be96530d93e9bd33cc182330de80a191a8864b4fc721617de6',
      },
    ),
    idCraneV611DriverCabin: const GameAssetDefinition(
      id: idCraneV611DriverCabin,
      sourceFilename: 'v6_1_1_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 338,
      height: 443,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '4122fc5751d4d2a9499a9aaac360389ad9c8c35aed64c087548ca0b21558d2d9',
      },
    ),
    idCraneV611CarrierExhaust: const GameAssetDefinition(
      id: idCraneV611CarrierExhaust,
      sourceFilename: 'v6_1_1_carrier_exhaust.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_exhaust.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 95,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '90b2740f1e03bd5c43146083627bfd9c5a0f220eab79096ded634ad6d0c8062f',
      },
    ),
    idCraneV611CarrierEngineHood: const GameAssetDefinition(
      id: idCraneV611CarrierEngineHood,
      sourceFilename: 'v6_1_1_carrier_engine_hood.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_engine_hood.png',
      assetType: GameAssetType.excavatorComponent,
      width: 480,
      height: 174,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'edddc53e4e99161cee51bddcc2419f74849bb43a9b7210b977db60c3c40ab2cb',
      },
    ),
    idCraneV611CarrierFuelTank: const GameAssetDefinition(
      id: idCraneV611CarrierFuelTank,
      sourceFilename: 'v6_1_1_carrier_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 144,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '2ffd7589896f9029e1020703e9d27fe2ab2d51f943b2b200e84d798b897a9a34',
      },
    ),
    idCraneV611CarrierLadder: const GameAssetDefinition(
      id: idCraneV611CarrierLadder,
      sourceFilename: 'v6_1_1_carrier_ladder.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_ladder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 90,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '9c4061830e0dd1cb5eb298afa6c4b65e2634c93ae85f84ea3e90778d7004f298',
      },
    ),
    idCraneV611CarrierStoragePanels: const GameAssetDefinition(
      id: idCraneV611CarrierStoragePanels,
      sourceFilename: 'v6_1_1_carrier_storage_panels.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_storage_panels.png',
      assetType: GameAssetType.excavatorComponent,
      width: 78,
      height: 114,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'acd0a1f964a40e06d0cbe3ece2772e8b5196c3f04a6aa342594bafd1585e04d0',
      },
    ),
    idCraneV611CarrierMudguards: const GameAssetDefinition(
      id: idCraneV611CarrierMudguards,
      sourceFilename: 'v6_1_1_carrier_mudguards.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_mudguards.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1397,
      height: 117,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '6cdb48793c30d797c3bfcab67fef63910459adc951f5a65e5a09b5410d9a1fd0',
      },
    ),
    idCraneV611SlewingPlatform: const GameAssetDefinition(
      id: idCraneV611SlewingPlatform,
      sourceFilename: 'v6_1_1_slewing_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_slewing_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 380,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '855f43a5d4eea9583d42e89f96aff1e82adadcc8aa0f881878da9df2496000dd',
      },
    ),
    idCraneV611Counterweight: const GameAssetDefinition(
      id: idCraneV611Counterweight,
      sourceFilename: 'v6_1_1_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 265,
      height: 218,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '2ac3bb1ae75ab02ad7ee91187612aabc485b2a515728e015be573c2a869ce781',
      },
    ),
    idCraneV611RotatingSuperstructure: const GameAssetDefinition(
      id: idCraneV611RotatingSuperstructure,
      sourceFilename: 'v6_1_1_rotating_superstructure.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_rotating_superstructure.png',
      assetType: GameAssetType.excavatorComponent,
      width: 715,
      height: 366,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '4c0a740c541b9a8d2e67393c39ef421f0b6bfb04d5c39f796646730c44fc721d',
      },
    ),
    idCraneV611RearRopeGuidePulley: const GameAssetDefinition(
      id: idCraneV611RearRopeGuidePulley,
      sourceFilename: 'v6_1_1_rear_rope_guide_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_rear_rope_guide_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 132,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '98b5c9ed5be343776ea870af87111660ffec51dd180f838bbe789236cab8caa4',
      },
    ),
    idCraneV611RearRopeGuideBracket: const GameAssetDefinition(
      id: idCraneV611RearRopeGuideBracket,
      sourceFilename: 'v6_1_1_rear_rope_guide_bracket.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_rear_rope_guide_bracket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 126,
      height: 104,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'dc5c325c4212125b66507189d4c492a4c588c1cb3d15f3ab8896533caa3e09c2',
      },
    ),
    idCraneV611Handrail: const GameAssetDefinition(
      id: idCraneV611Handrail,
      sourceFilename: 'v6_1_1_handrail.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_handrail.png',
      assetType: GameAssetType.excavatorComponent,
      width: 157,
      height: 23,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '837b3f24b7fffca59070fd995bc7e203afe00a0cf0a0a6c3d8f0473c50f02786',
      },
    ),
    idCraneV611WinchDrum: const GameAssetDefinition(
      id: idCraneV611WinchDrum,
      sourceFilename: 'v6_1_1_winch_drum.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_winch_drum.png',
      assetType: GameAssetType.excavatorComponent,
      width: 155,
      height: 53,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '4414277484e6e777404f65c66fcf3f11f8170687353d32d913bdc3ff8e53c91a',
      },
    ),
    idCraneV611WinchPlatform: const GameAssetDefinition(
      id: idCraneV611WinchPlatform,
      sourceFilename: 'v6_1_1_winch_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_winch_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 192,
      height: 21,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '26b82dc846f8dff7bb8268e30ae16951310336ef38b595951d21c6d47be35821',
      },
    ),
    idCraneV611BoomSection1: const GameAssetDefinition(
      id: idCraneV611BoomSection1,
      sourceFilename: 'v6_1_1_boom_section_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_section_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 568,
      height: 229,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'd206b762ef2ac01e02e65b21ec6f0367cddf7c8f69fe74bc6a3b58ad1f457dbb',
      },
    ),
    idCraneV611BoomSection2: const GameAssetDefinition(
      id: idCraneV611BoomSection2,
      sourceFilename: 'v6_1_1_boom_section_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_section_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 500,
      height: 221,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '6eae31ea2a738e4e873531d9f742db412658e6df4206c982f1be0c744f8d50fe',
      },
    ),
    idCraneV611BoomSection3: const GameAssetDefinition(
      id: idCraneV611BoomSection3,
      sourceFilename: 'v6_1_1_boom_section_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_section_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 450,
      height: 211,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '11a8bb6a067f047ad26feb53b3fe0a88d017105ed534a0e19cf58488d9ef0bd3',
      },
    ),
    idCraneV611BoomTipPulley: const GameAssetDefinition(
      id: idCraneV611BoomTipPulley,
      sourceFilename: 'v6_1_1_boom_tip_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_tip_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 96,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '713e403a3fd0a067fac6ee4a80c3987bdcfb6e411afd26e9517ee0466d72b445',
      },
    ),
    idCraneV611BoomLowerPulley: const GameAssetDefinition(
      id: idCraneV611BoomLowerPulley,
      sourceFilename: 'v6_1_1_boom_lower_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_lower_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 94,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '0e67a03529556f7c7475025447fe2f442b9d0c05156ab6df0a8569fec8e983a4',
      },
    ),
    idCraneV611BoomHead: const GameAssetDefinition(
      id: idCraneV611BoomHead,
      sourceFilename: 'v6_1_1_boom_head.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_head.png',
      assetType: GameAssetType.excavatorComponent,
      width: 114,
      height: 269,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'cb6967595dd4e713523c2f657ed5f3163c484ffa99cfce29d789ad5c1cb50229',
      },
    ),
    idCraneV611HydraulicClevisPin: const GameAssetDefinition(
      id: idCraneV611HydraulicClevisPin,
      sourceFilename: 'v6_1_1_hydraulic_clevis_pin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_hydraulic_clevis_pin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 67,
      height: 67,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '9e09d347e957a8cfa77d3405f31095e0836ef4de7f40668fdcb214941cccd205',
      },
    ),
    idCraneV611CableAttachment: const GameAssetDefinition(
      id: idCraneV611CableAttachment,
      sourceFilename: 'v6_1_1_cable_attachment.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_cable_attachment.png',
      assetType: GameAssetType.excavatorComponent,
      width: 79,
      height: 37,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '95f626aff3afc006b9531c7eeafcd0c7e74ce4d296fbbfd9272b22b12258724c',
      },
    ),
    idCraneV611HookBlock: const GameAssetDefinition(
      id: idCraneV611HookBlock,
      sourceFilename: 'v6_1_1_hook_block.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_hook_block.png',
      assetType: GameAssetType.excavatorComponent,
      width: 116,
      height: 166,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '2d505525cc58a32530da4c05262f7a2356063591dc77e1752891d12558887ea0',
      },
    ),
    idCraneV611LiftingHook: const GameAssetDefinition(
      id: idCraneV611LiftingHook,
      sourceFilename: 'v6_1_1_lifting_hook.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_lifting_hook.png',
      assetType: GameAssetType.excavatorComponent,
      width: 70,
      height: 120,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '1d7c56833b355ed653ba74f2e7ad24befb63b3406039523d8e4e19dcb677ba94',
      },
    ),
    idCraneV611MidOutriggerHousing: const GameAssetDefinition(
      id: idCraneV611MidOutriggerHousing,
      sourceFilename: 'v6_1_1_mid_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_mid_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 73,
      height: 155,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '1e58e4cc037fc798e3343ee6047043b89334126e2dcc9a4ad0b27d3692ec0f29',
      },
    ),
    idCraneV611MidOutriggerFootpad: const GameAssetDefinition(
      id: idCraneV611MidOutriggerFootpad,
      sourceFilename: 'v6_1_1_mid_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_mid_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 40,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '999af7e6caa4760775146a12db860284250e579008691be7333d161da32f454f',
      },
    ),
    idCraneV611OutriggerLeg: const GameAssetDefinition(
      id: idCraneV611OutriggerLeg,
      sourceFilename: 'v6_1_1_outrigger_leg.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_outrigger_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 69,
      height: 165,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '519f440f3cb46302fb7188199a632d1d90c54f944345e227a81023bc97f56993',
      },
    ),
    idCraneV611OutriggerFootpad: const GameAssetDefinition(
      id: idCraneV611OutriggerFootpad,
      sourceFilename: 'v6_1_1_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 43,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '3a5258a072432d72ff67ab121406f8cee6235ec1156257d14da5b06b13d0bbe8',
      },
    ),
    idCraneV611UpperCabGlass: const GameAssetDefinition(
      id: idCraneV611UpperCabGlass,
      sourceFilename: 'v6_1_1_upper_cab_glass.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_upper_cab_glass.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'e816dd7f5666edc3dd7ed1456b72788b2b2f8f332b0a88857485900d14cba9ae',
      },
    ),
    idCraneV611LuffingCylinderBarrel: const GameAssetDefinition(
      id: idCraneV611LuffingCylinderBarrel,
      sourceFilename: 'v6_1_1_luffing_cylinder_barrel.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_luffing_cylinder_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 408,
      height: 61,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '340aca39202449dad4eed7a4f2828533566b5fed4b38e02d24001438c0100a43',
      },
    ),
    idCraneV611LuffingPistonRod: const GameAssetDefinition(
      id: idCraneV611LuffingPistonRod,
      sourceFilename: 'v6_1_1_luffing_piston_rod.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_luffing_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 436,
      height: 36,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '9cf9693e70c56a5a2e7669d58421887edcafb442bd6410da5ff92908361d4f6d',
      },
    ),
    idCraneV611CarrierChassis: const GameAssetDefinition(
      id: idCraneV611CarrierChassis,
      sourceFilename: 'v6_1_1_carrier_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_carrier_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1988,
      height: 313,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '271bb58477c5532bb3b056a56cfa3720a21293e4b9f172334c0aa420647f3c91',
      },
    ),
    idCraneV611OutriggerHousing: const GameAssetDefinition(
      id: idCraneV611OutriggerHousing,
      sourceFilename: 'v6_1_1_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 186,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '4b5b1c25dbd49dc010295ef8474d79a7e810f7f3d8a1b9de8cc9a71f45819602',
      },
    ),
    idCraneV611RearOutriggerPiston: const GameAssetDefinition(
      id: idCraneV611RearOutriggerPiston,
      sourceFilename: 'v6_1_1_rear_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_rear_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 32,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'f09fa7dd851f3a112e802957871b6fd28b0d4445247827ff5da8002b011f66b6',
      },
    ),
    idCraneV611MidOutriggerPiston: const GameAssetDefinition(
      id: idCraneV611MidOutriggerPiston,
      sourceFilename: 'v6_1_1_mid_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_mid_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 29,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '76df7eaec9804488ba2cf0dc7c7afb6e515c6028296ce2b6d9a0a79a9c2fcf17',
      },
    ),
    idCraneV611UpperCabFrame: const GameAssetDefinition(
      id: idCraneV611UpperCabFrame,
      sourceFilename: 'v6_1_1_upper_cab_frame.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_upper_cab_frame.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'afde5eeea27598931ee41e5219c8bded88bf2c91392a6644217e97989a288a67',
      },
    ),
    idCraneV611UpperOperatorCabin: const GameAssetDefinition(
      id: idCraneV611UpperOperatorCabin,
      sourceFilename: 'v6_1_1_upper_operator_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_upper_operator_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'c81ab3c98a0d060a51ddb42c3de13d2bbf688d3a0496d2445f9becd817410a3e',
      },
    ),
    idCraneV611BoomBase: const GameAssetDefinition(
      id: idCraneV611BoomBase,
      sourceFilename: 'v6_1_1_boom_base.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_base.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1479,
      height: 257,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            'd608c6d53461c9b9cfab1c34066fa553ceabd6814a40b09dd1a19ce91363f002',
      },
    ),
    idCraneV611OutriggerBeam: const GameAssetDefinition(
      id: idCraneV611OutriggerBeam,
      sourceFilename: 'v6_1_1_outrigger_beam.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_outrigger_beam.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 54,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_1_approved_sprite',
        'sha256':
            '73cb795ad03adda843fb7cf9553b749c5cd92f308bab70e6a3f748c764330837',
      },
    ),
    idCraneV612WheelAxle1: const GameAssetDefinition(
      id: idCraneV612WheelAxle1,
      sourceFilename: 'v6_1_2_wheel_axle_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_wheel_axle_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '6c37a9983b4bedc015a3619621e9bb798a494a5ff647d65e2c5b9c483cfc142f',
      },
    ),
    idCraneV612WheelAxle2: const GameAssetDefinition(
      id: idCraneV612WheelAxle2,
      sourceFilename: 'v6_1_2_wheel_axle_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_wheel_axle_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '47ef16a86cfa12809d9b874b436a89e05da710608e73a0ea838fde3f461e45cc',
      },
    ),
    idCraneV612WheelAxle3: const GameAssetDefinition(
      id: idCraneV612WheelAxle3,
      sourceFilename: 'v6_1_2_wheel_axle_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_wheel_axle_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '1392d96d3316669115c508298d5b739a05edee6485fc5ddc8f3219d2241d19a5',
      },
    ),
    idCraneV612WheelAxle4: const GameAssetDefinition(
      id: idCraneV612WheelAxle4,
      sourceFilename: 'v6_1_2_wheel_axle_4.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_wheel_axle_4.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '13f5864ad996501e1c1672e0869c154c16f59a81ac03c619231184f707bdefcb',
      },
    ),
    idCraneV612WheelAxle5: const GameAssetDefinition(
      id: idCraneV612WheelAxle5,
      sourceFilename: 'v6_1_2_wheel_axle_5.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_wheel_axle_5.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'bd778c74f2ffd9be96530d93e9bd33cc182330de80a191a8864b4fc721617de6',
      },
    ),
    idCraneV612DriverCabin: const GameAssetDefinition(
      id: idCraneV612DriverCabin,
      sourceFilename: 'v6_1_2_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 338,
      height: 443,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '4122fc5751d4d2a9499a9aaac360389ad9c8c35aed64c087548ca0b21558d2d9',
      },
    ),
    idCraneV612CarrierExhaust: const GameAssetDefinition(
      id: idCraneV612CarrierExhaust,
      sourceFilename: 'v6_1_2_carrier_exhaust.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_exhaust.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 95,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '90b2740f1e03bd5c43146083627bfd9c5a0f220eab79096ded634ad6d0c8062f',
      },
    ),
    idCraneV612CarrierEngineHood: const GameAssetDefinition(
      id: idCraneV612CarrierEngineHood,
      sourceFilename: 'v6_1_2_carrier_engine_hood.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_engine_hood.png',
      assetType: GameAssetType.excavatorComponent,
      width: 480,
      height: 174,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'edddc53e4e99161cee51bddcc2419f74849bb43a9b7210b977db60c3c40ab2cb',
      },
    ),
    idCraneV612CarrierFuelTank: const GameAssetDefinition(
      id: idCraneV612CarrierFuelTank,
      sourceFilename: 'v6_1_2_carrier_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 144,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '2ffd7589896f9029e1020703e9d27fe2ab2d51f943b2b200e84d798b897a9a34',
      },
    ),
    idCraneV612CarrierLadder: const GameAssetDefinition(
      id: idCraneV612CarrierLadder,
      sourceFilename: 'v6_1_2_carrier_ladder.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_ladder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 90,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '9c4061830e0dd1cb5eb298afa6c4b65e2634c93ae85f84ea3e90778d7004f298',
      },
    ),
    idCraneV612CarrierStoragePanels: const GameAssetDefinition(
      id: idCraneV612CarrierStoragePanels,
      sourceFilename: 'v6_1_2_carrier_storage_panels.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_storage_panels.png',
      assetType: GameAssetType.excavatorComponent,
      width: 78,
      height: 114,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'acd0a1f964a40e06d0cbe3ece2772e8b5196c3f04a6aa342594bafd1585e04d0',
      },
    ),
    idCraneV612CarrierMudguards: const GameAssetDefinition(
      id: idCraneV612CarrierMudguards,
      sourceFilename: 'v6_1_2_carrier_mudguards.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_mudguards.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1397,
      height: 117,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '6cdb48793c30d797c3bfcab67fef63910459adc951f5a65e5a09b5410d9a1fd0',
      },
    ),
    idCraneV612SlewingPlatform: const GameAssetDefinition(
      id: idCraneV612SlewingPlatform,
      sourceFilename: 'v6_1_2_slewing_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_slewing_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 380,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '855f43a5d4eea9583d42e89f96aff1e82adadcc8aa0f881878da9df2496000dd',
      },
    ),
    idCraneV612Counterweight: const GameAssetDefinition(
      id: idCraneV612Counterweight,
      sourceFilename: 'v6_1_2_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 265,
      height: 218,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '2ac3bb1ae75ab02ad7ee91187612aabc485b2a515728e015be573c2a869ce781',
      },
    ),
    idCraneV612RotatingSuperstructure: const GameAssetDefinition(
      id: idCraneV612RotatingSuperstructure,
      sourceFilename: 'v6_1_2_rotating_superstructure.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_rotating_superstructure.png',
      assetType: GameAssetType.excavatorComponent,
      width: 715,
      height: 366,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '4c0a740c541b9a8d2e67393c39ef421f0b6bfb04d5c39f796646730c44fc721d',
      },
    ),
    idCraneV612RearRopeGuidePulley: const GameAssetDefinition(
      id: idCraneV612RearRopeGuidePulley,
      sourceFilename: 'v6_1_2_rear_rope_guide_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_rear_rope_guide_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 132,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '98b5c9ed5be343776ea870af87111660ffec51dd180f838bbe789236cab8caa4',
      },
    ),
    idCraneV612RearRopeGuideBracket: const GameAssetDefinition(
      id: idCraneV612RearRopeGuideBracket,
      sourceFilename: 'v6_1_2_rear_rope_guide_bracket.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_rear_rope_guide_bracket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 126,
      height: 104,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'dc5c325c4212125b66507189d4c492a4c588c1cb3d15f3ab8896533caa3e09c2',
      },
    ),
    idCraneV612Handrail: const GameAssetDefinition(
      id: idCraneV612Handrail,
      sourceFilename: 'v6_1_2_handrail.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_handrail.png',
      assetType: GameAssetType.excavatorComponent,
      width: 157,
      height: 23,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '837b3f24b7fffca59070fd995bc7e203afe00a0cf0a0a6c3d8f0473c50f02786',
      },
    ),
    idCraneV612WinchDrum: const GameAssetDefinition(
      id: idCraneV612WinchDrum,
      sourceFilename: 'v6_1_2_winch_drum.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_winch_drum.png',
      assetType: GameAssetType.excavatorComponent,
      width: 155,
      height: 53,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '4414277484e6e777404f65c66fcf3f11f8170687353d32d913bdc3ff8e53c91a',
      },
    ),
    idCraneV612WinchPlatform: const GameAssetDefinition(
      id: idCraneV612WinchPlatform,
      sourceFilename: 'v6_1_2_winch_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_winch_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 192,
      height: 21,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '26b82dc846f8dff7bb8268e30ae16951310336ef38b595951d21c6d47be35821',
      },
    ),
    idCraneV612BoomSection1: const GameAssetDefinition(
      id: idCraneV612BoomSection1,
      sourceFilename: 'v6_1_2_boom_section_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_section_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 568,
      height: 216,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '9a17f3c009ac9658fbddb93555e2cdd14d8826598a47cb09d4263b05647d48aa',
      },
    ),
    idCraneV612BoomSection2: const GameAssetDefinition(
      id: idCraneV612BoomSection2,
      sourceFilename: 'v6_1_2_boom_section_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_section_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 500,
      height: 202,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '10fd796f2cd5e944dc0814bbc0b55d25dd2b0e2c33ec1faad499e75039b8d18c',
      },
    ),
    idCraneV612BoomSection3: const GameAssetDefinition(
      id: idCraneV612BoomSection3,
      sourceFilename: 'v6_1_2_boom_section_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_section_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 450,
      height: 188,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '4d0ddd365aa69ad5453f0b50aa835406d61d55eae74484641c508b416491fb47',
      },
    ),
    idCraneV612BoomTipPulley: const GameAssetDefinition(
      id: idCraneV612BoomTipPulley,
      sourceFilename: 'v6_1_2_boom_tip_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_tip_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 96,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '713e403a3fd0a067fac6ee4a80c3987bdcfb6e411afd26e9517ee0466d72b445',
      },
    ),
    idCraneV612BoomLowerPulley: const GameAssetDefinition(
      id: idCraneV612BoomLowerPulley,
      sourceFilename: 'v6_1_2_boom_lower_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_lower_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 94,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '0e67a03529556f7c7475025447fe2f442b9d0c05156ab6df0a8569fec8e983a4',
      },
    ),
    idCraneV612BoomHead: const GameAssetDefinition(
      id: idCraneV612BoomHead,
      sourceFilename: 'v6_1_2_boom_head.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_head.png',
      assetType: GameAssetType.excavatorComponent,
      width: 114,
      height: 269,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'cb6967595dd4e713523c2f657ed5f3163c484ffa99cfce29d789ad5c1cb50229',
      },
    ),
    idCraneV612HydraulicClevisPin: const GameAssetDefinition(
      id: idCraneV612HydraulicClevisPin,
      sourceFilename: 'v6_1_2_hydraulic_clevis_pin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_hydraulic_clevis_pin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 67,
      height: 67,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '9e09d347e957a8cfa77d3405f31095e0836ef4de7f40668fdcb214941cccd205',
      },
    ),
    idCraneV612CableAttachment: const GameAssetDefinition(
      id: idCraneV612CableAttachment,
      sourceFilename: 'v6_1_2_cable_attachment.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_cable_attachment.png',
      assetType: GameAssetType.excavatorComponent,
      width: 79,
      height: 37,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '95f626aff3afc006b9531c7eeafcd0c7e74ce4d296fbbfd9272b22b12258724c',
      },
    ),
    idCraneV612HookBlock: const GameAssetDefinition(
      id: idCraneV612HookBlock,
      sourceFilename: 'v6_1_2_hook_block.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_hook_block.png',
      assetType: GameAssetType.excavatorComponent,
      width: 116,
      height: 166,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '2d505525cc58a32530da4c05262f7a2356063591dc77e1752891d12558887ea0',
      },
    ),
    idCraneV612LiftingHook: const GameAssetDefinition(
      id: idCraneV612LiftingHook,
      sourceFilename: 'v6_1_2_lifting_hook.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_lifting_hook.png',
      assetType: GameAssetType.excavatorComponent,
      width: 70,
      height: 120,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '1d7c56833b355ed653ba74f2e7ad24befb63b3406039523d8e4e19dcb677ba94',
      },
    ),
    idCraneV612MidOutriggerHousing: const GameAssetDefinition(
      id: idCraneV612MidOutriggerHousing,
      sourceFilename: 'v6_1_2_mid_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_mid_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 73,
      height: 155,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '1e58e4cc037fc798e3343ee6047043b89334126e2dcc9a4ad0b27d3692ec0f29',
      },
    ),
    idCraneV612MidOutriggerFootpad: const GameAssetDefinition(
      id: idCraneV612MidOutriggerFootpad,
      sourceFilename: 'v6_1_2_mid_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_mid_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 40,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '999af7e6caa4760775146a12db860284250e579008691be7333d161da32f454f',
      },
    ),
    idCraneV612OutriggerLeg: const GameAssetDefinition(
      id: idCraneV612OutriggerLeg,
      sourceFilename: 'v6_1_2_outrigger_leg.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_outrigger_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 69,
      height: 165,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '519f440f3cb46302fb7188199a632d1d90c54f944345e227a81023bc97f56993',
      },
    ),
    idCraneV612OutriggerFootpad: const GameAssetDefinition(
      id: idCraneV612OutriggerFootpad,
      sourceFilename: 'v6_1_2_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 43,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '3a5258a072432d72ff67ab121406f8cee6235ec1156257d14da5b06b13d0bbe8',
      },
    ),
    idCraneV612UpperCabGlass: const GameAssetDefinition(
      id: idCraneV612UpperCabGlass,
      sourceFilename: 'v6_1_2_upper_cab_glass.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_upper_cab_glass.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'e816dd7f5666edc3dd7ed1456b72788b2b2f8f332b0a88857485900d14cba9ae',
      },
    ),
    idCraneV612LuffingCylinderBarrel: const GameAssetDefinition(
      id: idCraneV612LuffingCylinderBarrel,
      sourceFilename: 'v6_1_2_luffing_cylinder_barrel.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_luffing_cylinder_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 408,
      height: 61,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '340aca39202449dad4eed7a4f2828533566b5fed4b38e02d24001438c0100a43',
      },
    ),
    idCraneV612LuffingPistonRod: const GameAssetDefinition(
      id: idCraneV612LuffingPistonRod,
      sourceFilename: 'v6_1_2_luffing_piston_rod.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_luffing_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 436,
      height: 44,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'aaa8fc1d15ed4247a5aa96053793c2e9484dd9aa1c1e0c4eb9f046f5118aea8a',
      },
    ),
    idCraneV612CarrierChassis: const GameAssetDefinition(
      id: idCraneV612CarrierChassis,
      sourceFilename: 'v6_1_2_carrier_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_carrier_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1988,
      height: 313,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '271bb58477c5532bb3b056a56cfa3720a21293e4b9f172334c0aa420647f3c91',
      },
    ),
    idCraneV612OutriggerHousing: const GameAssetDefinition(
      id: idCraneV612OutriggerHousing,
      sourceFilename: 'v6_1_2_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 186,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '4b5b1c25dbd49dc010295ef8474d79a7e810f7f3d8a1b9de8cc9a71f45819602',
      },
    ),
    idCraneV612RearOutriggerPiston: const GameAssetDefinition(
      id: idCraneV612RearOutriggerPiston,
      sourceFilename: 'v6_1_2_rear_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_rear_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 32,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'f09fa7dd851f3a112e802957871b6fd28b0d4445247827ff5da8002b011f66b6',
      },
    ),
    idCraneV612MidOutriggerPiston: const GameAssetDefinition(
      id: idCraneV612MidOutriggerPiston,
      sourceFilename: 'v6_1_2_mid_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_mid_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 29,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '76df7eaec9804488ba2cf0dc7c7afb6e515c6028296ce2b6d9a0a79a9c2fcf17',
      },
    ),
    idCraneV612UpperCabFrame: const GameAssetDefinition(
      id: idCraneV612UpperCabFrame,
      sourceFilename: 'v6_1_2_upper_cab_frame.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_upper_cab_frame.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'afde5eeea27598931ee41e5219c8bded88bf2c91392a6644217e97989a288a67',
      },
    ),
    idCraneV612UpperOperatorCabin: const GameAssetDefinition(
      id: idCraneV612UpperOperatorCabin,
      sourceFilename: 'v6_1_2_upper_operator_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_upper_operator_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'c81ab3c98a0d060a51ddb42c3de13d2bbf688d3a0496d2445f9becd817410a3e',
      },
    ),
    idCraneV612BoomBase: const GameAssetDefinition(
      id: idCraneV612BoomBase,
      sourceFilename: 'v6_1_2_boom_base.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_boom_base.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1479,
      height: 257,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            'd608c6d53461c9b9cfab1c34066fa553ceabd6814a40b09dd1a19ce91363f002',
      },
    ),
    idCraneV612OutriggerBeam: const GameAssetDefinition(
      id: idCraneV612OutriggerBeam,
      sourceFilename: 'v6_1_2_outrigger_beam.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_2/components/v6_1_2_outrigger_beam.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 54,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_2_approved_sprite',
        'sha256':
            '73cb795ad03adda843fb7cf9553b749c5cd92f308bab70e6a3f748c764330837',
      },
    ),
    idCraneV613WheelAxle1: const GameAssetDefinition(
      id: idCraneV613WheelAxle1,
      sourceFilename: 'v6_1_3_wheel_axle_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_wheel_axle_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '6c37a9983b4bedc015a3619621e9bb798a494a5ff647d65e2c5b9c483cfc142f',
      },
    ),
    idCraneV613WheelAxle2: const GameAssetDefinition(
      id: idCraneV613WheelAxle2,
      sourceFilename: 'v6_1_3_wheel_axle_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_wheel_axle_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '47ef16a86cfa12809d9b874b436a89e05da710608e73a0ea838fde3f461e45cc',
      },
    ),
    idCraneV613WheelAxle3: const GameAssetDefinition(
      id: idCraneV613WheelAxle3,
      sourceFilename: 'v6_1_3_wheel_axle_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_wheel_axle_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '1392d96d3316669115c508298d5b739a05edee6485fc5ddc8f3219d2241d19a5',
      },
    ),
    idCraneV613WheelAxle4: const GameAssetDefinition(
      id: idCraneV613WheelAxle4,
      sourceFilename: 'v6_1_3_wheel_axle_4.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_wheel_axle_4.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '13f5864ad996501e1c1672e0869c154c16f59a81ac03c619231184f707bdefcb',
      },
    ),
    idCraneV613WheelAxle5: const GameAssetDefinition(
      id: idCraneV613WheelAxle5,
      sourceFilename: 'v6_1_3_wheel_axle_5.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_wheel_axle_5.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'bd778c74f2ffd9be96530d93e9bd33cc182330de80a191a8864b4fc721617de6',
      },
    ),
    idCraneV613DriverCabin: const GameAssetDefinition(
      id: idCraneV613DriverCabin,
      sourceFilename: 'v6_1_3_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 338,
      height: 443,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '4122fc5751d4d2a9499a9aaac360389ad9c8c35aed64c087548ca0b21558d2d9',
      },
    ),
    idCraneV613CarrierExhaust: const GameAssetDefinition(
      id: idCraneV613CarrierExhaust,
      sourceFilename: 'v6_1_3_carrier_exhaust.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_exhaust.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 95,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '90b2740f1e03bd5c43146083627bfd9c5a0f220eab79096ded634ad6d0c8062f',
      },
    ),
    idCraneV613CarrierEngineHood: const GameAssetDefinition(
      id: idCraneV613CarrierEngineHood,
      sourceFilename: 'v6_1_3_carrier_engine_hood.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_engine_hood.png',
      assetType: GameAssetType.excavatorComponent,
      width: 480,
      height: 174,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'edddc53e4e99161cee51bddcc2419f74849bb43a9b7210b977db60c3c40ab2cb',
      },
    ),
    idCraneV613CarrierFuelTank: const GameAssetDefinition(
      id: idCraneV613CarrierFuelTank,
      sourceFilename: 'v6_1_3_carrier_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 144,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '2ffd7589896f9029e1020703e9d27fe2ab2d51f943b2b200e84d798b897a9a34',
      },
    ),
    idCraneV613CarrierLadder: const GameAssetDefinition(
      id: idCraneV613CarrierLadder,
      sourceFilename: 'v6_1_3_carrier_ladder.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_ladder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 90,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '9c4061830e0dd1cb5eb298afa6c4b65e2634c93ae85f84ea3e90778d7004f298',
      },
    ),
    idCraneV613CarrierStoragePanels: const GameAssetDefinition(
      id: idCraneV613CarrierStoragePanels,
      sourceFilename: 'v6_1_3_carrier_storage_panels.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_storage_panels.png',
      assetType: GameAssetType.excavatorComponent,
      width: 78,
      height: 114,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'acd0a1f964a40e06d0cbe3ece2772e8b5196c3f04a6aa342594bafd1585e04d0',
      },
    ),
    idCraneV613CarrierMudguards: const GameAssetDefinition(
      id: idCraneV613CarrierMudguards,
      sourceFilename: 'v6_1_3_carrier_mudguards.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_mudguards.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1397,
      height: 117,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '6cdb48793c30d797c3bfcab67fef63910459adc951f5a65e5a09b5410d9a1fd0',
      },
    ),
    idCraneV613SlewingPlatform: const GameAssetDefinition(
      id: idCraneV613SlewingPlatform,
      sourceFilename: 'v6_1_3_slewing_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_slewing_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 380,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '855f43a5d4eea9583d42e89f96aff1e82adadcc8aa0f881878da9df2496000dd',
      },
    ),
    idCraneV613Counterweight: const GameAssetDefinition(
      id: idCraneV613Counterweight,
      sourceFilename: 'v6_1_3_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 265,
      height: 218,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '2ac3bb1ae75ab02ad7ee91187612aabc485b2a515728e015be573c2a869ce781',
      },
    ),
    idCraneV613RotatingSuperstructure: const GameAssetDefinition(
      id: idCraneV613RotatingSuperstructure,
      sourceFilename: 'v6_1_3_rotating_superstructure.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_rotating_superstructure.png',
      assetType: GameAssetType.excavatorComponent,
      width: 715,
      height: 366,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '4c0a740c541b9a8d2e67393c39ef421f0b6bfb04d5c39f796646730c44fc721d',
      },
    ),
    idCraneV613RearRopeGuidePulley: const GameAssetDefinition(
      id: idCraneV613RearRopeGuidePulley,
      sourceFilename: 'v6_1_3_rear_rope_guide_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_rear_rope_guide_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 132,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '98b5c9ed5be343776ea870af87111660ffec51dd180f838bbe789236cab8caa4',
      },
    ),
    idCraneV613RearRopeGuideBracket: const GameAssetDefinition(
      id: idCraneV613RearRopeGuideBracket,
      sourceFilename: 'v6_1_3_rear_rope_guide_bracket.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_rear_rope_guide_bracket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 126,
      height: 104,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'dc5c325c4212125b66507189d4c492a4c588c1cb3d15f3ab8896533caa3e09c2',
      },
    ),
    idCraneV613Handrail: const GameAssetDefinition(
      id: idCraneV613Handrail,
      sourceFilename: 'v6_1_3_handrail.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_handrail.png',
      assetType: GameAssetType.excavatorComponent,
      width: 157,
      height: 23,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '837b3f24b7fffca59070fd995bc7e203afe00a0cf0a0a6c3d8f0473c50f02786',
      },
    ),
    idCraneV613WinchDrum: const GameAssetDefinition(
      id: idCraneV613WinchDrum,
      sourceFilename: 'v6_1_3_winch_drum.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_winch_drum.png',
      assetType: GameAssetType.excavatorComponent,
      width: 155,
      height: 53,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '4414277484e6e777404f65c66fcf3f11f8170687353d32d913bdc3ff8e53c91a',
      },
    ),
    idCraneV613WinchPlatform: const GameAssetDefinition(
      id: idCraneV613WinchPlatform,
      sourceFilename: 'v6_1_3_winch_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_winch_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 192,
      height: 21,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '26b82dc846f8dff7bb8268e30ae16951310336ef38b595951d21c6d47be35821',
      },
    ),
    idCraneV613BoomSection1: const GameAssetDefinition(
      id: idCraneV613BoomSection1,
      sourceFilename: 'v6_1_3_boom_section_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_section_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 522,
      height: 242,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '4b66cbd7a716c65b1d52a49f84e56d25bf1ec777be265544a2084bc9f3b81774',
      },
    ),
    idCraneV613BoomSection2: const GameAssetDefinition(
      id: idCraneV613BoomSection2,
      sourceFilename: 'v6_1_3_boom_section_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_section_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 460,
      height: 226,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '5f1e682b7604ed377ec9154ddae6cee02c7dcbf8c334aea08b8dba880662cbe8',
      },
    ),
    idCraneV613BoomSection3: const GameAssetDefinition(
      id: idCraneV613BoomSection3,
      sourceFilename: 'v6_1_3_boom_section_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_section_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 414,
      height: 210,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '7e2a868d9ba0a6ab0428887696a9509b1344a066df48bd97c153da67e60fddd3',
      },
    ),
    idCraneV613BoomTipPulley: const GameAssetDefinition(
      id: idCraneV613BoomTipPulley,
      sourceFilename: 'v6_1_3_boom_tip_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_tip_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 96,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '713e403a3fd0a067fac6ee4a80c3987bdcfb6e411afd26e9517ee0466d72b445',
      },
    ),
    idCraneV613BoomLowerPulley: const GameAssetDefinition(
      id: idCraneV613BoomLowerPulley,
      sourceFilename: 'v6_1_3_boom_lower_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_lower_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 94,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '0e67a03529556f7c7475025447fe2f442b9d0c05156ab6df0a8569fec8e983a4',
      },
    ),
    idCraneV613BoomHead: const GameAssetDefinition(
      id: idCraneV613BoomHead,
      sourceFilename: 'v6_1_3_boom_head.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_head.png',
      assetType: GameAssetType.excavatorComponent,
      width: 105,
      height: 301,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '1784dee9a31a352f9d56365bf094836de0c4b7f585f7acbda57679806ec7a068',
      },
    ),
    idCraneV613HydraulicClevisPin: const GameAssetDefinition(
      id: idCraneV613HydraulicClevisPin,
      sourceFilename: 'v6_1_3_hydraulic_clevis_pin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_hydraulic_clevis_pin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 76,
      height: 76,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'bcfff66178d8dfda0e2618d3f1db21f880a2994ac6a64ab611feaabfd02cf174',
      },
    ),
    idCraneV613CableAttachment: const GameAssetDefinition(
      id: idCraneV613CableAttachment,
      sourceFilename: 'v6_1_3_cable_attachment.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_cable_attachment.png',
      assetType: GameAssetType.excavatorComponent,
      width: 79,
      height: 37,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '95f626aff3afc006b9531c7eeafcd0c7e74ce4d296fbbfd9272b22b12258724c',
      },
    ),
    idCraneV613HookBlock: const GameAssetDefinition(
      id: idCraneV613HookBlock,
      sourceFilename: 'v6_1_3_hook_block.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_hook_block.png',
      assetType: GameAssetType.excavatorComponent,
      width: 128,
      height: 176,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '517976b4134696626271815603e00b7cc8424b742695bd242086f838301a5468',
      },
    ),
    idCraneV613LiftingHook: const GameAssetDefinition(
      id: idCraneV613LiftingHook,
      sourceFilename: 'v6_1_3_lifting_hook.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_lifting_hook.png',
      assetType: GameAssetType.excavatorComponent,
      width: 84,
      height: 126,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '7c9226cae8d81c97247bede3146cec97fa78e5d83af1a5b8d169ba57d7573203',
      },
    ),
    idCraneV613MidOutriggerHousing: const GameAssetDefinition(
      id: idCraneV613MidOutriggerHousing,
      sourceFilename: 'v6_1_3_mid_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_mid_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 73,
      height: 155,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '1e58e4cc037fc798e3343ee6047043b89334126e2dcc9a4ad0b27d3692ec0f29',
      },
    ),
    idCraneV613MidOutriggerFootpad: const GameAssetDefinition(
      id: idCraneV613MidOutriggerFootpad,
      sourceFilename: 'v6_1_3_mid_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_mid_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 40,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '999af7e6caa4760775146a12db860284250e579008691be7333d161da32f454f',
      },
    ),
    idCraneV613OutriggerLeg: const GameAssetDefinition(
      id: idCraneV613OutriggerLeg,
      sourceFilename: 'v6_1_3_outrigger_leg.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_outrigger_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 69,
      height: 165,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '519f440f3cb46302fb7188199a632d1d90c54f944345e227a81023bc97f56993',
      },
    ),
    idCraneV613OutriggerFootpad: const GameAssetDefinition(
      id: idCraneV613OutriggerFootpad,
      sourceFilename: 'v6_1_3_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 43,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '3a5258a072432d72ff67ab121406f8cee6235ec1156257d14da5b06b13d0bbe8',
      },
    ),
    idCraneV613UpperCabGlass: const GameAssetDefinition(
      id: idCraneV613UpperCabGlass,
      sourceFilename: 'v6_1_3_upper_cab_glass.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_upper_cab_glass.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'e816dd7f5666edc3dd7ed1456b72788b2b2f8f332b0a88857485900d14cba9ae',
      },
    ),
    idCraneV613LuffingCylinderBarrel: const GameAssetDefinition(
      id: idCraneV613LuffingCylinderBarrel,
      sourceFilename: 'v6_1_3_luffing_cylinder_barrel.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_luffing_cylinder_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 428,
      height: 76,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'e0c471d72a3f69cbbf32e025502b5c8acccf510e598ff77d5a0611bfb4e3ef71',
      },
    ),
    idCraneV613LuffingPistonRod: const GameAssetDefinition(
      id: idCraneV613LuffingPistonRod,
      sourceFilename: 'v6_1_3_luffing_piston_rod.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_luffing_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 450,
      height: 54,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'f10fa1e97a8b6cf0fe77ac8716b787c7cac714e5f761857cb741d8c9ac9a655d',
      },
    ),
    idCraneV613CarrierChassis: const GameAssetDefinition(
      id: idCraneV613CarrierChassis,
      sourceFilename: 'v6_1_3_carrier_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_carrier_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1988,
      height: 313,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '271bb58477c5532bb3b056a56cfa3720a21293e4b9f172334c0aa420647f3c91',
      },
    ),
    idCraneV613OutriggerHousing: const GameAssetDefinition(
      id: idCraneV613OutriggerHousing,
      sourceFilename: 'v6_1_3_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 186,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '4b5b1c25dbd49dc010295ef8474d79a7e810f7f3d8a1b9de8cc9a71f45819602',
      },
    ),
    idCraneV613RearOutriggerPiston: const GameAssetDefinition(
      id: idCraneV613RearOutriggerPiston,
      sourceFilename: 'v6_1_3_rear_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_rear_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 32,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'f09fa7dd851f3a112e802957871b6fd28b0d4445247827ff5da8002b011f66b6',
      },
    ),
    idCraneV613MidOutriggerPiston: const GameAssetDefinition(
      id: idCraneV613MidOutriggerPiston,
      sourceFilename: 'v6_1_3_mid_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_mid_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 29,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '76df7eaec9804488ba2cf0dc7c7afb6e515c6028296ce2b6d9a0a79a9c2fcf17',
      },
    ),
    idCraneV613UpperCabFrame: const GameAssetDefinition(
      id: idCraneV613UpperCabFrame,
      sourceFilename: 'v6_1_3_upper_cab_frame.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_upper_cab_frame.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            'f3465ceee2f5a0503205ce7ba2c6c6f732acacd6896ff104fa09f1a9d9b2d882',
      },
    ),
    idCraneV613UpperOperatorCabin: const GameAssetDefinition(
      id: idCraneV613UpperOperatorCabin,
      sourceFilename: 'v6_1_3_upper_operator_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_upper_operator_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '48f03f1e4fd7a23b46d6ea5812f401381c3871bfc19f4071bbac84cac9439b01',
      },
    ),
    idCraneV613BoomBase: const GameAssetDefinition(
      id: idCraneV613BoomBase,
      sourceFilename: 'v6_1_3_boom_base.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_boom_base.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1361,
      height: 288,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '3532b826a4958fe69b6c16e2657a10ab0bf7dd3004b47f70c5a7d7b7d0941d4c',
      },
    ),
    idCraneV613OutriggerBeam: const GameAssetDefinition(
      id: idCraneV613OutriggerBeam,
      sourceFilename: 'v6_1_3_outrigger_beam.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_3/components/v6_1_3_outrigger_beam.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 54,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_3_approved_sprite',
        'sha256':
            '73cb795ad03adda843fb7cf9553b749c5cd92f308bab70e6a3f748c764330837',
      },
    ),
    idCraneV614WheelAxle1: const GameAssetDefinition(
      id: idCraneV614WheelAxle1,
      sourceFilename: 'v6_1_4_wheel_axle_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_wheel_axle_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '6c37a9983b4bedc015a3619621e9bb798a494a5ff647d65e2c5b9c483cfc142f',
      },
    ),
    idCraneV614WheelAxle2: const GameAssetDefinition(
      id: idCraneV614WheelAxle2,
      sourceFilename: 'v6_1_4_wheel_axle_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_wheel_axle_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '47ef16a86cfa12809d9b874b436a89e05da710608e73a0ea838fde3f461e45cc',
      },
    ),
    idCraneV614WheelAxle3: const GameAssetDefinition(
      id: idCraneV614WheelAxle3,
      sourceFilename: 'v6_1_4_wheel_axle_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_wheel_axle_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '1392d96d3316669115c508298d5b739a05edee6485fc5ddc8f3219d2241d19a5',
      },
    ),
    idCraneV614WheelAxle4: const GameAssetDefinition(
      id: idCraneV614WheelAxle4,
      sourceFilename: 'v6_1_4_wheel_axle_4.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_wheel_axle_4.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '13f5864ad996501e1c1672e0869c154c16f59a81ac03c619231184f707bdefcb',
      },
    ),
    idCraneV614WheelAxle5: const GameAssetDefinition(
      id: idCraneV614WheelAxle5,
      sourceFilename: 'v6_1_4_wheel_axle_5.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_wheel_axle_5.png',
      assetType: GameAssetType.excavatorComponent,
      width: 250,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'bd778c74f2ffd9be96530d93e9bd33cc182330de80a191a8864b4fc721617de6',
      },
    ),
    idCraneV614DriverCabin: const GameAssetDefinition(
      id: idCraneV614DriverCabin,
      sourceFilename: 'v6_1_4_driver_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_driver_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 338,
      height: 443,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '4122fc5751d4d2a9499a9aaac360389ad9c8c35aed64c087548ca0b21558d2d9',
      },
    ),
    idCraneV614CarrierExhaust: const GameAssetDefinition(
      id: idCraneV614CarrierExhaust,
      sourceFilename: 'v6_1_4_carrier_exhaust.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_exhaust.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 95,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '90b2740f1e03bd5c43146083627bfd9c5a0f220eab79096ded634ad6d0c8062f',
      },
    ),
    idCraneV614CarrierEngineHood: const GameAssetDefinition(
      id: idCraneV614CarrierEngineHood,
      sourceFilename: 'v6_1_4_carrier_engine_hood.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_engine_hood.png',
      assetType: GameAssetType.excavatorComponent,
      width: 480,
      height: 174,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'edddc53e4e99161cee51bddcc2419f74849bb43a9b7210b977db60c3c40ab2cb',
      },
    ),
    idCraneV614CarrierFuelTank: const GameAssetDefinition(
      id: idCraneV614CarrierFuelTank,
      sourceFilename: 'v6_1_4_carrier_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 168,
      height: 144,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '2ffd7589896f9029e1020703e9d27fe2ab2d51f943b2b200e84d798b897a9a34',
      },
    ),
    idCraneV614CarrierLadder: const GameAssetDefinition(
      id: idCraneV614CarrierLadder,
      sourceFilename: 'v6_1_4_carrier_ladder.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_ladder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 90,
      height: 250,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '9c4061830e0dd1cb5eb298afa6c4b65e2634c93ae85f84ea3e90778d7004f298',
      },
    ),
    idCraneV614CarrierStoragePanels: const GameAssetDefinition(
      id: idCraneV614CarrierStoragePanels,
      sourceFilename: 'v6_1_4_carrier_storage_panels.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_storage_panels.png',
      assetType: GameAssetType.excavatorComponent,
      width: 78,
      height: 114,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'acd0a1f964a40e06d0cbe3ece2772e8b5196c3f04a6aa342594bafd1585e04d0',
      },
    ),
    idCraneV614CarrierMudguards: const GameAssetDefinition(
      id: idCraneV614CarrierMudguards,
      sourceFilename: 'v6_1_4_carrier_mudguards.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_mudguards.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1397,
      height: 117,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '6cdb48793c30d797c3bfcab67fef63910459adc951f5a65e5a09b5410d9a1fd0',
      },
    ),
    idCraneV614SlewingPlatform: const GameAssetDefinition(
      id: idCraneV614SlewingPlatform,
      sourceFilename: 'v6_1_4_slewing_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_slewing_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 380,
      height: 50,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '855f43a5d4eea9583d42e89f96aff1e82adadcc8aa0f881878da9df2496000dd',
      },
    ),
    idCraneV614Counterweight: const GameAssetDefinition(
      id: idCraneV614Counterweight,
      sourceFilename: 'v6_1_4_counterweight.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_counterweight.png',
      assetType: GameAssetType.excavatorComponent,
      width: 265,
      height: 218,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '2ac3bb1ae75ab02ad7ee91187612aabc485b2a515728e015be573c2a869ce781',
      },
    ),
    idCraneV614RotatingSuperstructure: const GameAssetDefinition(
      id: idCraneV614RotatingSuperstructure,
      sourceFilename: 'v6_1_4_rotating_superstructure.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_rotating_superstructure.png',
      assetType: GameAssetType.excavatorComponent,
      width: 715,
      height: 366,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '4c0a740c541b9a8d2e67393c39ef421f0b6bfb04d5c39f796646730c44fc721d',
      },
    ),
    idCraneV614RearRopeGuidePulley: const GameAssetDefinition(
      id: idCraneV614RearRopeGuidePulley,
      sourceFilename: 'v6_1_4_rear_rope_guide_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_rear_rope_guide_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 132,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '98b5c9ed5be343776ea870af87111660ffec51dd180f838bbe789236cab8caa4',
      },
    ),
    idCraneV614RearRopeGuideBracket: const GameAssetDefinition(
      id: idCraneV614RearRopeGuideBracket,
      sourceFilename: 'v6_1_4_rear_rope_guide_bracket.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_rear_rope_guide_bracket.png',
      assetType: GameAssetType.excavatorComponent,
      width: 126,
      height: 104,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'dc5c325c4212125b66507189d4c492a4c588c1cb3d15f3ab8896533caa3e09c2',
      },
    ),
    idCraneV614Handrail: const GameAssetDefinition(
      id: idCraneV614Handrail,
      sourceFilename: 'v6_1_4_handrail.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_handrail.png',
      assetType: GameAssetType.excavatorComponent,
      width: 157,
      height: 23,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '837b3f24b7fffca59070fd995bc7e203afe00a0cf0a0a6c3d8f0473c50f02786',
      },
    ),
    idCraneV614WinchDrum: const GameAssetDefinition(
      id: idCraneV614WinchDrum,
      sourceFilename: 'v6_1_4_winch_drum.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_winch_drum.png',
      assetType: GameAssetType.excavatorComponent,
      width: 155,
      height: 53,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '4414277484e6e777404f65c66fcf3f11f8170687353d32d913bdc3ff8e53c91a',
      },
    ),
    idCraneV614WinchPlatform: const GameAssetDefinition(
      id: idCraneV614WinchPlatform,
      sourceFilename: 'v6_1_4_winch_platform.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_winch_platform.png',
      assetType: GameAssetType.excavatorComponent,
      width: 192,
      height: 21,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '26b82dc846f8dff7bb8268e30ae16951310336ef38b595951d21c6d47be35821',
      },
    ),
    idCraneV614BoomSection1: const GameAssetDefinition(
      id: idCraneV614BoomSection1,
      sourceFilename: 'v6_1_4_boom_section_1.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_section_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 522,
      height: 242,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '4b66cbd7a716c65b1d52a49f84e56d25bf1ec777be265544a2084bc9f3b81774',
      },
    ),
    idCraneV614BoomSection2: const GameAssetDefinition(
      id: idCraneV614BoomSection2,
      sourceFilename: 'v6_1_4_boom_section_2.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_section_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 460,
      height: 226,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '5f1e682b7604ed377ec9154ddae6cee02c7dcbf8c334aea08b8dba880662cbe8',
      },
    ),
    idCraneV614BoomSection3: const GameAssetDefinition(
      id: idCraneV614BoomSection3,
      sourceFilename: 'v6_1_4_boom_section_3.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_section_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 414,
      height: 210,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '7e2a868d9ba0a6ab0428887696a9509b1344a066df48bd97c153da67e60fddd3',
      },
    ),
    idCraneV614BoomTipPulley: const GameAssetDefinition(
      id: idCraneV614BoomTipPulley,
      sourceFilename: 'v6_1_4_boom_tip_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_tip_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 96,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '713e403a3fd0a067fac6ee4a80c3987bdcfb6e411afd26e9517ee0466d72b445',
      },
    ),
    idCraneV614BoomLowerPulley: const GameAssetDefinition(
      id: idCraneV614BoomLowerPulley,
      sourceFilename: 'v6_1_4_boom_lower_pulley.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_lower_pulley.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 94,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '0e67a03529556f7c7475025447fe2f442b9d0c05156ab6df0a8569fec8e983a4',
      },
    ),
    idCraneV614BoomHead: const GameAssetDefinition(
      id: idCraneV614BoomHead,
      sourceFilename: 'v6_1_4_boom_head.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_head.png',
      assetType: GameAssetType.excavatorComponent,
      width: 105,
      height: 301,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '1784dee9a31a352f9d56365bf094836de0c4b7f585f7acbda57679806ec7a068',
      },
    ),
    idCraneV614HydraulicClevisPin: const GameAssetDefinition(
      id: idCraneV614HydraulicClevisPin,
      sourceFilename: 'v6_1_4_hydraulic_clevis_pin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_hydraulic_clevis_pin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 76,
      height: 76,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'bcfff66178d8dfda0e2618d3f1db21f880a2994ac6a64ab611feaabfd02cf174',
      },
    ),
    idCraneV614CableAttachment: const GameAssetDefinition(
      id: idCraneV614CableAttachment,
      sourceFilename: 'v6_1_4_cable_attachment.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_cable_attachment.png',
      assetType: GameAssetType.excavatorComponent,
      width: 79,
      height: 37,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '95f626aff3afc006b9531c7eeafcd0c7e74ce4d296fbbfd9272b22b12258724c',
      },
    ),
    idCraneV614HookBlock: const GameAssetDefinition(
      id: idCraneV614HookBlock,
      sourceFilename: 'v6_1_4_hook_block.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_hook_block.png',
      assetType: GameAssetType.excavatorComponent,
      width: 128,
      height: 176,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '517976b4134696626271815603e00b7cc8424b742695bd242086f838301a5468',
      },
    ),
    idCraneV614LiftingHook: const GameAssetDefinition(
      id: idCraneV614LiftingHook,
      sourceFilename: 'v6_1_4_lifting_hook.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_lifting_hook.png',
      assetType: GameAssetType.excavatorComponent,
      width: 84,
      height: 126,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '7c9226cae8d81c97247bede3146cec97fa78e5d83af1a5b8d169ba57d7573203',
      },
    ),
    idCraneV614MidOutriggerHousing: const GameAssetDefinition(
      id: idCraneV614MidOutriggerHousing,
      sourceFilename: 'v6_1_4_mid_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_mid_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 73,
      height: 155,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '1e58e4cc037fc798e3343ee6047043b89334126e2dcc9a4ad0b27d3692ec0f29',
      },
    ),
    idCraneV614MidOutriggerFootpad: const GameAssetDefinition(
      id: idCraneV614MidOutriggerFootpad,
      sourceFilename: 'v6_1_4_mid_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_mid_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 40,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '999af7e6caa4760775146a12db860284250e579008691be7333d161da32f454f',
      },
    ),
    idCraneV614OutriggerLeg: const GameAssetDefinition(
      id: idCraneV614OutriggerLeg,
      sourceFilename: 'v6_1_4_outrigger_leg.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_outrigger_leg.png',
      assetType: GameAssetType.excavatorComponent,
      width: 69,
      height: 165,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '519f440f3cb46302fb7188199a632d1d90c54f944345e227a81023bc97f56993',
      },
    ),
    idCraneV614OutriggerFootpad: const GameAssetDefinition(
      id: idCraneV614OutriggerFootpad,
      sourceFilename: 'v6_1_4_outrigger_footpad.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_outrigger_footpad.png',
      assetType: GameAssetType.excavatorComponent,
      width: 95,
      height: 43,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '3a5258a072432d72ff67ab121406f8cee6235ec1156257d14da5b06b13d0bbe8',
      },
    ),
    idCraneV614UpperCabGlass: const GameAssetDefinition(
      id: idCraneV614UpperCabGlass,
      sourceFilename: 'v6_1_4_upper_cab_glass.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_upper_cab_glass.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'e816dd7f5666edc3dd7ed1456b72788b2b2f8f332b0a88857485900d14cba9ae',
      },
    ),
    idCraneV614LuffingCylinderBarrel: const GameAssetDefinition(
      id: idCraneV614LuffingCylinderBarrel,
      sourceFilename: 'v6_1_4_luffing_cylinder_barrel.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_luffing_cylinder_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 428,
      height: 76,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'e0c471d72a3f69cbbf32e025502b5c8acccf510e598ff77d5a0611bfb4e3ef71',
      },
    ),
    idCraneV614LuffingPistonRod: const GameAssetDefinition(
      id: idCraneV614LuffingPistonRod,
      sourceFilename: 'v6_1_4_luffing_piston_rod.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_luffing_piston_rod.png',
      assetType: GameAssetType.excavatorComponent,
      width: 450,
      height: 54,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'f10fa1e97a8b6cf0fe77ac8716b787c7cac714e5f761857cb741d8c9ac9a655d',
      },
    ),
    idCraneV614CarrierChassis: const GameAssetDefinition(
      id: idCraneV614CarrierChassis,
      sourceFilename: 'v6_1_4_carrier_chassis.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_carrier_chassis.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1988,
      height: 313,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '271bb58477c5532bb3b056a56cfa3720a21293e4b9f172334c0aa420647f3c91',
      },
    ),
    idCraneV614OutriggerHousing: const GameAssetDefinition(
      id: idCraneV614OutriggerHousing,
      sourceFilename: 'v6_1_4_outrigger_housing.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_outrigger_housing.png',
      assetType: GameAssetType.excavatorComponent,
      width: 94,
      height: 186,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '4b5b1c25dbd49dc010295ef8474d79a7e810f7f3d8a1b9de8cc9a71f45819602',
      },
    ),
    idCraneV614RearOutriggerPiston: const GameAssetDefinition(
      id: idCraneV614RearOutriggerPiston,
      sourceFilename: 'v6_1_4_rear_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_rear_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 32,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'f09fa7dd851f3a112e802957871b6fd28b0d4445247827ff5da8002b011f66b6',
      },
    ),
    idCraneV614MidOutriggerPiston: const GameAssetDefinition(
      id: idCraneV614MidOutriggerPiston,
      sourceFilename: 'v6_1_4_mid_outrigger_piston.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_mid_outrigger_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 29,
      height: 148,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '76df7eaec9804488ba2cf0dc7c7afb6e515c6028296ce2b6d9a0a79a9c2fcf17',
      },
    ),
    idCraneV614UpperCabFrame: const GameAssetDefinition(
      id: idCraneV614UpperCabFrame,
      sourceFilename: 'v6_1_4_upper_cab_frame.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_upper_cab_frame.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            'f3465ceee2f5a0503205ce7ba2c6c6f732acacd6896ff104fa09f1a9d9b2d882',
      },
    ),
    idCraneV614UpperOperatorCabin: const GameAssetDefinition(
      id: idCraneV614UpperOperatorCabin,
      sourceFilename: 'v6_1_4_upper_operator_cabin.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_upper_operator_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 337,
      height: 315,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '48f03f1e4fd7a23b46d6ea5812f401381c3871bfc19f4071bbac84cac9439b01',
      },
    ),
    idCraneV614BoomBase: const GameAssetDefinition(
      id: idCraneV614BoomBase,
      sourceFilename: 'v6_1_4_boom_base.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_boom_base.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1361,
      height: 288,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '3532b826a4958fe69b6c16e2657a10ab0bf7dd3004b47f70c5a7d7b7d0941d4c',
      },
    ),
    idCraneV614OutriggerBeam: const GameAssetDefinition(
      id: idCraneV614OutriggerBeam,
      sourceFilename: 'v6_1_4_outrigger_beam.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane_v6_1_4/components/v6_1_4_outrigger_beam.png',
      assetType: GameAssetType.excavatorComponent,
      width: 96,
      height: 54,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'mobile_crane_v6_1_4_approved_sprite',
        'sha256':
            '73cb795ad03adda843fb7cf9553b749c5cd92f308bab70e6a3f748c764330837',
      },
    ),
    idCmxChassisFrame: const GameAssetDefinition(
      id: idCmxChassisFrame,
      sourceFilename: 'cmx_chassis_frame.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_chassis_frame.png',
      assetType: GameAssetType.excavatorComponent,
      width: 2074,
      height: 378,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '78f96a2df0a2d9bcd679e8b66bff6f79e0cd2045bf51e3dae97d2c655bbf09c4',
      },
    ),
    idCmxSuspensionTandem: const GameAssetDefinition(
      id: idCmxSuspensionTandem,
      sourceFilename: 'cmx_suspension_tandem.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_suspension_tandem.png',
      assetType: GameAssetType.excavatorComponent,
      width: 115,
      height: 181,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '6224569ecb397a2dcfc869b13995536b1f4c99ce5bf5ed66b36e20a405333b6a',
      },
    ),
    idCmxRearBumper: const GameAssetDefinition(
      id: idCmxRearBumper,
      sourceFilename: 'cmx_rear_bumper.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_rear_bumper.png',
      assetType: GameAssetType.excavatorComponent,
      width: 132,
      height: 163,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '6aefc410c381fdba1b27293151434e41d72c68a0838e3dd80554c3a3f64e0f7f',
      },
    ),
    idCmxRearLights: const GameAssetDefinition(
      id: idCmxRearLights,
      sourceFilename: 'cmx_rear_lights.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_rear_lights.png',
      assetType: GameAssetType.excavatorComponent,
      width: 51,
      height: 33,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '7bdb6ca21e50062d101517f1a56e07e1c5e19f90755c6cbd0547ef46512f4160',
      },
    ),
    idCmxFuelTank: const GameAssetDefinition(
      id: idCmxFuelTank,
      sourceFilename: 'cmx_fuel_tank.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_fuel_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 311,
      height: 169,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'c7103ffa2ecda4031a86fbd5e0068a51bb6cc315a5d94fc0f98a8023321a79be',
      },
    ),
    idCmxAirTanks: const GameAssetDefinition(
      id: idCmxAirTanks,
      sourceFilename: 'cmx_air_tanks.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_air_tanks.png',
      assetType: GameAssetType.excavatorComponent,
      width: 229,
      height: 109,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'c3a30cd7b5484930bc0966b2ba436b864f1ccb2f9c87fb353be11e5729d877c4',
      },
    ),
    idCmxBatteryToolbox: const GameAssetDefinition(
      id: idCmxBatteryToolbox,
      sourceFilename: 'cmx_battery_toolbox.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_battery_toolbox.png',
      assetType: GameAssetType.excavatorComponent,
      width: 151,
      height: 183,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'c935ddffaa16bf87fce70c5cdb0e680012e90a11a15ac6ef6af0ea25bfa39395',
      },
    ),
    idCmxRearWheelArches: const GameAssetDefinition(
      id: idCmxRearWheelArches,
      sourceFilename: 'cmx_rear_wheel_arches.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_rear_wheel_arches.png',
      assetType: GameAssetType.excavatorComponent,
      width: 701,
      height: 159,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '8ccf0fd5cfb9ffb67e3428c86f3b8eb00a6fa15240324a09bd71038673af8c6a',
      },
    ),
    idCmxMidWheelArch: const GameAssetDefinition(
      id: idCmxMidWheelArch,
      sourceFilename: 'cmx_mid_wheel_arch.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_mid_wheel_arch.png',
      assetType: GameAssetType.excavatorComponent,
      width: 321,
      height: 143,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'c00a17085f942576c982cb148b47ee36171e10f72787bea3b844ff3d4b29b3e7',
      },
    ),
    idCmxFrontWheelArch: const GameAssetDefinition(
      id: idCmxFrontWheelArch,
      sourceFilename: 'cmx_front_wheel_arch.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_front_wheel_arch.png',
      assetType: GameAssetType.excavatorComponent,
      width: 329,
      height: 282,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '727f05e29431a89b8bea5d41f3b30b8f4268ca8477381ba0c596c548a1a29662',
      },
    ),
    idCmxFrontBumper: const GameAssetDefinition(
      id: idCmxFrontBumper,
      sourceFilename: 'cmx_front_bumper.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_front_bumper.png',
      assetType: GameAssetType.excavatorComponent,
      width: 249,
      height: 177,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '5b509636527094f4f5eb306f76faf9fa5c4bf49885d5548ba2231ae0426ecd04',
      },
    ),
    idCmxFrontLights: const GameAssetDefinition(
      id: idCmxFrontLights,
      sourceFilename: 'cmx_front_lights.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_front_lights.png',
      assetType: GameAssetType.excavatorComponent,
      width: 101,
      height: 85,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '51c7f4d0492bccca0a3a376367315a134860f8cb1eff20b0ddac9aafd5ad69bc',
      },
    ),
    idCmxSideSteps: const GameAssetDefinition(
      id: idCmxSideSteps,
      sourceFilename: 'cmx_side_steps.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_side_steps.png',
      assetType: GameAssetType.excavatorComponent,
      width: 201,
      height: 221,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '172ccbf7a541ef49b6e5fd1a9f1279ad27be6035d1b59696f41fce7bf75df980',
      },
    ),
    idCmxWheelAxle1: const GameAssetDefinition(
      id: idCmxWheelAxle1,
      sourceFilename: 'cmx_wheel_axle_1.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_wheel_axle_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 297,
      height: 297,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'de7f15584bcd96614d4740a72a837b5d9e831e02e29d74895b6e4e6bdd66ec76',
      },
    ),
    idCmxWheelAxle2: const GameAssetDefinition(
      id: idCmxWheelAxle2,
      sourceFilename: 'cmx_wheel_axle_2.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_wheel_axle_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 297,
      height: 297,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '184bbe1dd9877da061469c109b512572aca0cb837e4decc8783b3d47ad69f1eb',
      },
    ),
    idCmxWheelAxle3: const GameAssetDefinition(
      id: idCmxWheelAxle3,
      sourceFilename: 'cmx_wheel_axle_3.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_wheel_axle_3.png',
      assetType: GameAssetType.excavatorComponent,
      width: 297,
      height: 297,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '68693bc340f9be50fbc90b48eaa7648e482eb1954a7b0f4070ca8971eb58853d',
      },
    ),
    idCmxWheelAxle4: const GameAssetDefinition(
      id: idCmxWheelAxle4,
      sourceFilename: 'cmx_wheel_axle_4.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_wheel_axle_4.png',
      assetType: GameAssetType.excavatorComponent,
      width: 297,
      height: 297,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '5e829d6fabb2c453d5724c6c32c01870e15a244c55cdc951e0612ff68d03a91b',
      },
    ),
    idCmxMixingDrum: const GameAssetDefinition(
      id: idCmxMixingDrum,
      sourceFilename: 'cmx_mixing_drum.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_mixing_drum.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1070,
      height: 618,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '772b4ca933e2369750dece9867789c2bcfd6c737888b7863dd89451d4ccab1f2',
      },
    ),
    idCmxDrumFrontSupport: const GameAssetDefinition(
      id: idCmxDrumFrontSupport,
      sourceFilename: 'cmx_drum_front_support.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_drum_front_support.png',
      assetType: GameAssetType.excavatorComponent,
      width: 210,
      height: 283,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '16c8e50741308cd189a2c316cf09224beecd16239bd1f4c993fdcc5c87672e6f',
      },
    ),
    idCmxDrumDriveMotor: const GameAssetDefinition(
      id: idCmxDrumDriveMotor,
      sourceFilename: 'cmx_drum_drive_motor.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_drum_drive_motor.png',
      assetType: GameAssetType.excavatorComponent,
      width: 176,
      height: 280,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '23792e5d102fb62005d1daf2d509262228d0b4d7dd2b41c6776c0372aa134148',
      },
    ),
    idCmxWaterTank: const GameAssetDefinition(
      id: idCmxWaterTank,
      sourceFilename: 'cmx_water_tank.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_water_tank.png',
      assetType: GameAssetType.excavatorComponent,
      width: 191,
      height: 195,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'c995495cd234a67a92d455b1c7701ed78d3314bc2299ccdf27d41802164b2dba',
      },
    ),
    idCmxDrumRearSupport: const GameAssetDefinition(
      id: idCmxDrumRearSupport,
      sourceFilename: 'cmx_drum_rear_support.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_drum_rear_support.png',
      assetType: GameAssetType.excavatorComponent,
      width: 184,
      height: 352,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '583c4bafc9333b228d45f53124de859071f6558750bdc5dba103b5ada72ea567',
      },
    ),
    idCmxExhaustStack: const GameAssetDefinition(
      id: idCmxExhaustStack,
      sourceFilename: 'cmx_exhaust_stack.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_exhaust_stack.png',
      assetType: GameAssetType.excavatorComponent,
      width: 137,
      height: 520,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '44f86e7404094a57113e560a4db0ffc3f809e6fa1c91561d88d1a76031f49a5f',
      },
    ),
    idCmxLoadingHopper: const GameAssetDefinition(
      id: idCmxLoadingHopper,
      sourceFilename: 'cmx_loading_hopper.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_loading_hopper.png',
      assetType: GameAssetType.excavatorComponent,
      width: 243,
      height: 208,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '823a450af8e398b9cef10dd45f93fc010296856518a44097574b4c597d205955',
      },
    ),
    idCmxRearFrameAndRailings: const GameAssetDefinition(
      id: idCmxRearFrameAndRailings,
      sourceFilename: 'cmx_rear_frame_and_railings.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_rear_frame_and_railings.png',
      assetType: GameAssetType.excavatorComponent,
      width: 226,
      height: 483,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'd64e31d9d706f282344dc665f64007db2f26a1cbba9a62c27f7bfb6a79e6765b',
      },
    ),
    idCmxChutePivotAssembly: const GameAssetDefinition(
      id: idCmxChutePivotAssembly,
      sourceFilename: 'cmx_chute_pivot_assembly.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_chute_pivot_assembly.png',
      assetType: GameAssetType.excavatorComponent,
      width: 151,
      height: 119,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '29918b0b02af041da3d428f4bcad7c4255056aba01d0604677a1741aefc397d6',
      },
    ),
    idCmxChuteHydraulicPiston: const GameAssetDefinition(
      id: idCmxChuteHydraulicPiston,
      sourceFilename: 'cmx_chute_hydraulic_piston.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_chute_hydraulic_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 57,
      height: 44,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'e6bfde9a0941acb9f702fd9107011af551387ab22341f43a713c99111d996e12',
      },
    ),
    idCmxChuteHydraulicBarrel: const GameAssetDefinition(
      id: idCmxChuteHydraulicBarrel,
      sourceFilename: 'cmx_chute_hydraulic_barrel.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_chute_hydraulic_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 101,
      height: 68,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '6bd7b095a9a07121854898a3935214ac8184959ec2b0e91efd94d28a17bea794',
      },
    ),
    idCmxChuteSupportArm: const GameAssetDefinition(
      id: idCmxChuteSupportArm,
      sourceFilename: 'cmx_chute_support_arm.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_chute_support_arm.png',
      assetType: GameAssetType.excavatorComponent,
      width: 64,
      height: 82,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '6d15a826221684813fabd67e2d7eda2a3dcbe3f61d797ad434350685f0cadb78',
      },
    ),
    idCmxDischargeChuteMain: const GameAssetDefinition(
      id: idCmxDischargeChuteMain,
      sourceFilename: 'cmx_discharge_chute_main.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_discharge_chute_main.png',
      assetType: GameAssetType.excavatorComponent,
      width: 266,
      height: 213,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'e04deecf384ce976096d90bedbaf12da6aa76f004cc911d766aef1e701e970c0',
      },
    ),
    idCmxDischargeChuteExtension: const GameAssetDefinition(
      id: idCmxDischargeChuteExtension,
      sourceFilename: 'cmx_discharge_chute_extension.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_discharge_chute_extension.png',
      assetType: GameAssetType.excavatorComponent,
      width: 133,
      height: 114,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '440dad974cda36bdc6fac5e50002c2615b772139a5b3e9c5de111f6ead6eb750',
      },
    ),
    idCmxAccessLadder: const GameAssetDefinition(
      id: idCmxAccessLadder,
      sourceFilename: 'cmx_access_ladder.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_access_ladder.png',
      assetType: GameAssetType.excavatorComponent,
      width: 235,
      height: 542,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '9e6ad9b2ef61063a156195ce9594a3fd3a846148cc9c2c5b00a4983fae6fc458',
      },
    ),
    idCmxCabinBody: const GameAssetDefinition(
      id: idCmxCabinBody,
      sourceFilename: 'cmx_cabin_body.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_cabin_body.png',
      assetType: GameAssetType.excavatorComponent,
      width: 540,
      height: 458,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '116f6013d8263a6a27d91cbcf41c0ef50e5c127c7b9e3628bcab131a27924c15',
      },
    ),
    idCmxCabinInterior: const GameAssetDefinition(
      id: idCmxCabinInterior,
      sourceFilename: 'cmx_cabin_interior.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_cabin_interior.png',
      assetType: GameAssetType.excavatorComponent,
      width: 278,
      height: 137,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '7623be21b82aa9713716bc5680df603f26d4eeabe79dccf5dc6cddbdc7565edf',
      },
    ),
    idCmxSideWindows: const GameAssetDefinition(
      id: idCmxSideWindows,
      sourceFilename: 'cmx_side_windows.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_side_windows.png',
      assetType: GameAssetType.excavatorComponent,
      width: 294,
      height: 179,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '072f4e2eb425d4f40d298551d330770b470f6492c11ff16242aee0e1ef4330ac',
      },
    ),
    idCmxWindshield: const GameAssetDefinition(
      id: idCmxWindshield,
      sourceFilename: 'cmx_windshield.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_windshield.png',
      assetType: GameAssetType.excavatorComponent,
      width: 91,
      height: 181,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '7c12e3e148f1aefd34681fe95c8d17beecd62658778c5a22192e552312b8ab23',
      },
    ),
    idCmxCabinDoor: const GameAssetDefinition(
      id: idCmxCabinDoor,
      sourceFilename: 'cmx_cabin_door.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_cabin_door.png',
      assetType: GameAssetType.excavatorComponent,
      width: 261,
      height: 231,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': 'f21965e6485bd7bfe40e59a18d5bc60c5b3d5040d1b2aa45092d569409b234a7',
      },
    ),
    idCmxSideMirrors: const GameAssetDefinition(
      id: idCmxSideMirrors,
      sourceFilename: 'cmx_side_mirrors.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_side_mirrors.png',
      assetType: GameAssetType.excavatorComponent,
      width: 254,
      height: 230,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '81d44d87822c502220deeb5addd41c4dc00c6b58a07e5b813a54cd4f74bfb46f',
      },
    ),
    idCmxRoofBeacon: const GameAssetDefinition(
      id: idCmxRoofBeacon,
      sourceFilename: 'cmx_roof_beacon.png',
      targetAssetPath:
          'assets/images/vehicles/cement_mixer_truck_v1_2/components/cmx_roof_beacon.png',
      assetType: GameAssetType.excavatorComponent,
      width: 86,
      height: 52,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'cement_mixer_v1_2_approved_sprite',
        'sha256': '5c9c77d9acb660bf7a3ccabf791f2b8260e02084ac4b0e8370127608012ab494',
      },
    ),
    'cmx_v2_chassis_body': const GameAssetDefinition(
      id: 'cmx_v2_chassis_body',
      sourceFilename: 'cmx_v2_chassis_body.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/chassis/cmx_v2_chassis_body.png',
      assetType: GameAssetType.excavatorComponent,
      width: 1170,
      height: 551,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_cabin': const GameAssetDefinition(
      id: 'cmx_v2_cabin',
      sourceFilename: 'cmx_v2_cabin.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/cabin/cmx_v2_cabin.png',
      assetType: GameAssetType.excavatorComponent,
      width: 326,
      height: 350,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_wheel_rear': const GameAssetDefinition(
      id: 'cmx_v2_wheel_rear',
      sourceFilename: 'cmx_v2_wheel_rear.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/wheels/cmx_v2_wheel_rear.png',
      assetType: GameAssetType.excavatorComponent,
      width: 172,
      height: 172,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_wheel_mid': const GameAssetDefinition(
      id: 'cmx_v2_wheel_mid',
      sourceFilename: 'cmx_v2_wheel_mid.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/wheels/cmx_v2_wheel_mid.png',
      assetType: GameAssetType.excavatorComponent,
      width: 172,
      height: 172,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_wheel_front': const GameAssetDefinition(
      id: 'cmx_v2_wheel_front',
      sourceFilename: 'cmx_v2_wheel_front.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/wheels/cmx_v2_wheel_front.png',
      assetType: GameAssetType.excavatorComponent,
      width: 172,
      height: 172,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_drum_master': const GameAssetDefinition(
      id: 'cmx_v2_drum_master',
      sourceFilename: 'cmx_v2_drum_master.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/drum/cmx_v2_drum_master.png',
      assetType: GameAssetType.excavatorComponent,
      width: 566,
      height: 358,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_internal_blade_1': const GameAssetDefinition(
      id: 'cmx_v2_internal_blade_1',
      sourceFilename: 'cmx_v2_internal_blade_1.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/drum/cmx_v2_internal_blade_1.png',
      assetType: GameAssetType.excavatorComponent,
      width: 64,
      height: 64,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_internal_blade_2': const GameAssetDefinition(
      id: 'cmx_v2_internal_blade_2',
      sourceFilename: 'cmx_v2_internal_blade_2.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/drum/cmx_v2_internal_blade_2.png',
      assetType: GameAssetType.excavatorComponent,
      width: 64,
      height: 64,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_rear_support_roller': const GameAssetDefinition(
      id: 'cmx_v2_rear_support_roller',
      sourceFilename: 'cmx_v2_rear_support_roller.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/support_rollers/cmx_v2_rear_support_roller.png',
      assetType: GameAssetType.excavatorComponent,
      width: 55,
      height: 48,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_front_support_roller': const GameAssetDefinition(
      id: 'cmx_v2_front_support_roller',
      sourceFilename: 'cmx_v2_front_support_roller.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/support_rollers/cmx_v2_front_support_roller.png',
      assetType: GameAssetType.excavatorComponent,
      width: 50,
      height: 44,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_chute_main': const GameAssetDefinition(
      id: 'cmx_v2_chute_main',
      sourceFilename: 'cmx_v2_chute_main.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/chute/cmx_v2_chute_main.png',
      assetType: GameAssetType.excavatorComponent,
      width: 146,
      height: 125,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_chute_extension': const GameAssetDefinition(
      id: 'cmx_v2_chute_extension',
      sourceFilename: 'cmx_v2_chute_extension.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/chute/cmx_v2_chute_extension.png',
      assetType: GameAssetType.excavatorComponent,
      width: 113,
      height: 110,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_chute_hyd_barrel': const GameAssetDefinition(
      id: 'cmx_v2_chute_hyd_barrel',
      sourceFilename: 'cmx_v2_chute_hyd_barrel.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/chute/cmx_v2_chute_hyd_barrel.png',
      assetType: GameAssetType.excavatorComponent,
      width: 70,
      height: 58,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    'cmx_v2_chute_hyd_piston': const GameAssetDefinition(
      id: 'cmx_v2_chute_hyd_piston',
      sourceFilename: 'cmx_v2_chute_hyd_piston.png',
      targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/chute/cmx_v2_chute_hyd_piston.png',
      assetType: GameAssetType.excavatorComponent,
      width: 57,
      height: 47,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    for (int i = 0; i < 12; i++)
      'cmx_v2_drum_frame_${i.toString().padLeft(2, '0')}': GameAssetDefinition(
        id: 'cmx_v2_drum_frame_${i.toString().padLeft(2, '0')}',
        sourceFilename: 'cmx_v2_drum_frame_${i.toString().padLeft(2, '0')}.png',
        targetAssetPath: 'assets/images/vehicles/cement_mixer_truck_v2/drum_animation/cmx_v2_drum_frame_${i.toString().padLeft(2, '0')}.png',
        assetType: GameAssetType.excavatorComponent,
        width: 566,
        height: 358,
        hasAlpha: true,
        qaTier: 'clean',
      ),
    'excavator_full_illustration': const GameAssetDefinition(
      id: 'excavator_full_illustration',
      sourceFilename: 'excavator_custom_manual_name.png',
      targetAssetPath: 'assets/images/excavator/excavator_custom_manual_name.png',
      assetType: GameAssetType.excavatorIllustration,
      width: 2315,
      height: 1262,
      hasAlpha: true,
      isTemporaryVisual: true,
      md5: 'a1fa5b5dadea2df0cb8e7fedc4b3c459',
      qaTier: 'clean',
      metadata: {
        'processor_asset_id': 1,
        'label': 'Complete Side-View Excavator (Fallback Transparent PNG)',
        'notes':
            'Preserved fallback complete vehicle sprite; superseded by 8 approved '
            'articulated components from Stage 13.3.',
      },
    ),
    'construction_site_backdrop': const GameAssetDefinition(
      id: 'construction_site_backdrop',
      sourceFilename: 'construction_site_panoramic_background_15.png',
      targetAssetPath:
          'assets/images/environment/construction_site_panoramic_background_15.png',
      assetType: GameAssetType.background,
      width: 2752,
      height: 1536,
      hasAlpha: false,
      isTemporaryVisual: false,
      qaTier: 'clean',
      metadata: {
        'label': 'Side-View Construction Site Panoramic Scene',
        'notes':
            'Includes sky, distant hills, flat construction lane, dirt pile, '
            'excavation pit, and soil strata cross-section.',
      },
    ),
  };

  /// Reports that all eight isolated excavator component sprites are approved and integrated.
  static const ExcavatorArtworkStatus excavatorArtworkStatus =
      ExcavatorArtworkStatus(
    hasCompleteVisual: true,
    availablePartialParts: {
      'undercarriage':
          'assets/images/excavator/components/excavator_undercarriage.png',
      'chassis': 'assets/images/excavator/components/excavator_chassis.png',
      'cabin': 'assets/images/excavator/components/excavator_cabin.png',
      'boom': 'assets/images/excavator/components/excavator_boom.png',
      'stick': 'assets/images/excavator/components/excavator_stick.png',
      'bucket': 'assets/images/excavator/components/excavator_bucket.png',
      'hydraulic_cylinder':
          'assets/images/excavator/components/excavator_cylinder_barrel.png',
      'hydraulic_rod':
          'assets/images/excavator/components/excavator_piston_rod.png',
    },
    missingRequiredParts: [],
  );

  /// Returns all registered active asset definitions.
  List<GameAssetDefinition> getAllDefinitions() =>
      _activeManifest.values.toList();

  /// Retrieves an asset definition by unique identifier.
  GameAssetDefinition? getAsset(String id) => _activeManifest[id];

  /// Returns `true` when [id] maps directly to a verified isolated component sprite.
  bool isResolvedIsolatedAsset(String id) {
    final def = _activeManifest[id];
    if (def == null) return false;
    return def.metadata['asset_identity_status'] != 'unresolved_isolated_sprite';
  }

  /// Asset IDs registered for compatibility that lack an isolated source cutout
  /// and are explicitly rendered procedurally instead of mis-mapping sheets.
  List<String> get unresolvedVehicleAssetIds => _activeManifest.entries
      .where(
        (e) =>
            e.value.metadata['asset_identity_status'] ==
            'unresolved_isolated_sprite',
      )
      .map((e) => e.key)
      .toList();

  /// Total estimated decoded RGBA texture memory (bytes) for active manifest assets.
  int get totalEstimatedMemoryBytes => _activeManifest.values
      .fold<int>(0, (sum, def) => sum + def.decodedMemoryBytes);

  /// Parses an exported processor `game_assets_manifest.json` string strictly into
  /// validated [GameAssetDefinition] records without silently ignoring invalid entries.
  static List<GameAssetDefinition> parseExportManifestJson(String jsonSource) {
    final doc = GameManifestDocument.parseAndValidate(jsonSource);
    return doc.entries
        .map(
          (entry) => GameAssetDefinition(
            id: 'asset_${entry.assetId}',
            sourceFilename: entry.originalFilename,
            targetAssetPath: entry.path,
            assetType: _inferAssetType(entry.path, entry.category),
            width: entry.width,
            height: entry.height,
            hasAlpha: !entry.path.contains('panoramic_background'),
            isTemporaryVisual:
                entry.path.contains('excavator_custom_manual_name'),
            md5: entry.md5,
            qaTier: entry.qaTier,
            metadata: {
              'category': entry.category,
              'status': entry.status,
            },
          ),
        )
        .toList();
  }

  static GameAssetType _inferAssetType(String path, String category) {
    if (path.startsWith('assets/spritesheets/')) {
      return GameAssetType.spritesheet;
    }
    if (path.contains('panoramic_background')) {
      return GameAssetType.background;
    }
    if (path.startsWith('assets/images/excavator/')) {
      return GameAssetType.excavatorIllustration;
    }
    if (category == 'environment') {
      return GameAssetType.background;
    }
    return GameAssetType.excavatorComponent;
  }

  /// Asynchronously preloads all active manifest assets into Flame's image cache
  /// using bounded parallel batches. Never reloads on each frame and gracefully
  /// skips missing optional assets.
  Future<Map<String, ui.Image>> preloadAssets(
    Images images, {
    Set<String>? includeAssetIds,
    Set<String>? excludeAssetIds,
  }) async {
    final loadedImages = <String, ui.Image>{};
    final defs = _activeManifest.values.where((def) {
      if (includeAssetIds != null && !includeAssetIds.contains(def.id)) {
        return false;
      }
      if (excludeAssetIds != null && excludeAssetIds.contains(def.id)) {
        return false;
      }
      return true;
    }).toList(growable: false);

    Future<void> loadOne(GameAssetDefinition def) async {
      final key = AssetPathResolver.resolveFlameImageKey(def.targetAssetPath);
      if (images.containsKey(key)) {
        try {
          loadedImages[def.id] = images.fromCache(key);
          return;
        } catch (_) {
          // If fromCache throws assertion in test, fall back
        }
      }
      try {
        await Flame.bundle.load(def.targetAssetPath);
        final image = await images.load(key);
        loadedImages[def.id] = image;
      } catch (e) {
        debugPrint(
          'Warning: Game asset "${def.id}" ($key) failed to preload: $e',
        );
      }
    }

    for (final def in defs) {
      await loadOne(def);
    }

    return loadedImages;
  }

  /// Checks if an asset exists in Flame's cache.
  bool isLoaded(Images images, String assetId) {
    return getImage(images, assetId) != null;
  }

  /// Retrieves a loaded image from Flame's cache, or null if unavailable.
  ui.Image? getImage(Images images, String assetId) {
    final def = _activeManifest[assetId];
    if (def == null) return null;
    final key = AssetPathResolver.resolveFlameImageKey(def.targetAssetPath);
    if (!images.containsKey(key)) return null;
    try {
      return images.fromCache(key);
    } catch (_) {
      return null;
    }
  }

  /// Loads and caches [ExcavatorComponentsManifest] from bundled Stage 13.3 metadata.
  Future<ExcavatorComponentsManifest?> loadComponentManifest() async {
    if (_cachedComponentManifest != null) {
      return _cachedComponentManifest;
    }
    try {
      final rawJson = await Flame.bundle.loadString(
        componentManifestAssetPath,
        cache: false,
      );
      _cachedComponentManifest =
          ExcavatorComponentsManifest.parseJson(rawJson);
      return _cachedComponentManifest;
    } catch (e) {
      debugPrint(
        'Warning: Excavator component manifest failed to load from $componentManifestAssetPath: $e',
      );
      return null;
    }
  }

  ExcavatorComponentsManifest? get cachedComponentManifest =>
      _cachedComponentManifest;

  /// Builds cached [Sprite] wrappers for all loaded modular components without reloading textures.
  ExcavatorSpriteSet getComponentSprites(Images images) {
    Sprite? spriteFor(String id) {
      final img = getImage(images, id);
      return img != null ? Sprite(img) : null;
    }

    return ExcavatorSpriteSet(
      undercarriage: spriteFor(idUndercarriage),
      chassis: spriteFor(idChassis),
      cabin: spriteFor(idCabin),
      boom: spriteFor(idBoom),
      stick: spriteFor(idStick),
      bucket: spriteFor(idBucket),
      cylinderBarrel: spriteFor(idCylinderBarrel),
      pistonRod: spriteFor(idPistonRod),
      fallbackIllustration: spriteFor('excavator_full_illustration'),
    );
  }

  /// Preloads approved Environment V2.1 parallax layers (A–G), modular
  /// ground/soil textures, and standalone world-object sprites on demand.
  /// Never loads [excludedGraniteTerrainAssetPath].
  Future<Map<String, ui.Image>> preloadEnvironmentV21CoreAssets(
    Images images, {
    bool includeExtraGroundTextures = false,
  }) async {
    final loaded = <String, ui.Image>{};
    final paths = <String>{
      ...EnvironmentV21Catalog.coreRuntimeAssetPaths,
      if (includeExtraGroundTextures)
        'assets/images/environment/ground/Clay terrain texture.png',
    };
    for (final fullPath in paths) {
      if (fullPath == excludedGraniteTerrainAssetPath) continue;
      final key = AssetPathResolver.resolveFlameImageKey(fullPath);
      if (images.containsKey(key)) {
        try {
          loaded[fullPath] = images.fromCache(key);
          continue;
        } catch (_) {}
      }
      try {
        await Flame.bundle.load(fullPath);
        loaded[fullPath] = await images.load(key);
      } catch (e) {
        debugPrint('Warning: Environment V2.1 asset "$fullPath" skipped: $e');
      }
    }
    return loaded;
  }

  ui.Image? _cachedImageByPath(Images images, String assetPath) {
    if (assetPath == excludedGraniteTerrainAssetPath) return null;
    final key = AssetPathResolver.resolveFlameImageKey(assetPath);
    if (!images.containsKey(key)) return null;
    try {
      return images.fromCache(key);
    } catch (_) {
      return null;
    }
  }

  /// Returns loaded seven-layer parallax images keyed by `layer_a`..`layer_g`.
  Map<String, ui.Image> getParallaxImages(Images images) {
    final out = <String, ui.Image>{};
    for (final layer in EnvironmentParallaxController.defaultLayers) {
      final img = _cachedImageByPath(images, layer.assetPath);
      if (img != null) out[layer.id] = img;
    }
    return out;
  }

  /// Resolves the modular V2.1 ground/soil texture image for [profile].
  ui.Image? getEnvironmentGroundImage(
    Images images,
    TerrainSurfaceProfile profile,
  ) {
    final spec = EnvironmentV21Catalog.groundSpecForProfile(profile);
    return _cachedImageByPath(images, spec.primaryGroundAsset);
  }

  /// Returns loaded V2.1 world-object sprites keyed by asset path.
  Map<String, ui.Image> getEnvironmentObjectImages(Images images) {
    final out = <String, ui.Image>{};
    for (final spec in EnvironmentV21Catalog.worldObjects.values) {
      final img = _cachedImageByPath(images, spec.assetPath);
      if (img != null) out[spec.assetPath] = img;
    }
    return out;
  }
}
