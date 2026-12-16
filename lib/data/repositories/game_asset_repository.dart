import 'dart:ui' as ui;
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/foundation.dart';
import '../../core/utils/asset_path_resolver.dart';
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
  static const String idTelehandlerCab = 'telehandler_cab';
  static const String idTelehandlerBoomBase = 'telehandler_boom_base';
  static const String idTelehandlerBoomInner = 'telehandler_boom_inner';
  static const String idTelehandlerForkCarriage = 'telehandler_fork_carriage';
  static const String idTelehandlerFrontWheel = 'telehandler_front_wheel';
  static const String idTelehandlerRearWheel = 'telehandler_rear_wheel';
  static const String idTelehandlerOutrigger = 'telehandler_outrigger';

  static const String idBackhoeChassis = 'backhoe_chassis';
  static const String idBackhoeCab = 'backhoe_cab';
  static const String idBackhoeFrontArm = 'backhoe_front_arm';
  static const String idBackhoeFrontBucket = 'backhoe_front_bucket';
  static const String idBackhoeRearBoom = 'backhoe_rear_boom';
  static const String idBackhoeRearDipper = 'backhoe_rear_dipper';
  static const String idBackhoeRearBucket = 'backhoe_rear_bucket';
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

  static const String idCraneChassis = 'crane_chassis';
  static const String idCraneCab = 'crane_cab';
  static const String idCraneSuperstructure = 'crane_superstructure';
  static const String idCraneBoomBase = 'crane_boom_base';
  static const String idCraneBoomInner = 'crane_boom_inner';
  static const String idCraneHookBlock = 'crane_hook_block';
  static const String idCraneWheel = 'crane_wheel';
  static const String idCraneOutrigger = 'crane_outrigger';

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
      sourceFilename: 'telehandler_ground_contact_animation_cutout_16.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_ground_contact_animation_cutout_16.png',
      assetType: GameAssetType.excavatorComponent,
      width: 176,
      height: 70,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'unresolved_isolated_sprite',
        'notes':
            'Source Telehandler packs contain whole-machine frames and mechanical sub-parts without an isolated side-view chassis body; rendered procedurally in TelehandlerComponent.',
      },
    ),
    idTelehandlerCab: const GameAssetDefinition(
      id: idTelehandlerCab,
      sourceFilename: 'telehandler_ground_contact_animation_cutout_04.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_ground_contact_animation_cutout_04.png',
      assetType: GameAssetType.excavatorComponent,
      width: 84,
      height: 288,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {
        'asset_identity_status': 'unresolved_isolated_sprite',
        'notes':
            'Source Telehandler packs lack an isolated side-view cab cutout; rendered procedurally attached to chassis in TelehandlerComponent.',
      },
    ),
    idTelehandlerBoomBase: const GameAssetDefinition(
      id: idTelehandlerBoomBase,
      sourceFilename:
          'telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 221,
      height: 87,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idTelehandlerBoomInner: const GameAssetDefinition(
      id: idTelehandlerBoomInner,
      sourceFilename:
          'telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_03.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_telescopic_boom_extension_retraction_and_lifting_animation_cutout_03.png',
      assetType: GameAssetType.excavatorComponent,
      width: 127,
      height: 53,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idTelehandlerForkCarriage: const GameAssetDefinition(
      id: idTelehandlerForkCarriage,
      sourceFilename:
          'telehandler_fork_carriage_fork_tines_tilting_and_load_lifting_animation_cutout_12.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_fork_carriage_fork_tines_tilting_and_load_lifting_animation_cutout_12.png',
      assetType: GameAssetType.excavatorComponent,
      width: 156,
      height: 112,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idTelehandlerFrontWheel: const GameAssetDefinition(
      id: idTelehandlerFrontWheel,
      sourceFilename: 'telehandler_wheel_movement_cutout_02.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_wheel_movement_cutout_02.png',
      assetType: GameAssetType.excavatorComponent,
      width: 219,
      height: 220,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idTelehandlerRearWheel: const GameAssetDefinition(
      id: idTelehandlerRearWheel,
      sourceFilename: 'telehandler_wheel_movement_cutout_02.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_wheel_movement_cutout_02.png',
      assetType: GameAssetType.excavatorComponent,
      width: 219,
      height: 220,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idTelehandlerOutrigger: const GameAssetDefinition(
      id: idTelehandlerOutrigger,
      sourceFilename: 'telehandler_outriggers_animation_cutout_04.png',
      targetAssetPath:
          'assets/images/vehicles/telehandler/components/telehandler_outriggers_animation_cutout_04.png',
      assetType: GameAssetType.excavatorComponent,
      width: 164,
      height: 275,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeChassis: const GameAssetDefinition(
      id: idBackhoeChassis,
      sourceFilename: 'backhoe_loader_backhoe_loader_engine_system_1_cutout_05.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_engine_system_1_cutout_05.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 384,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeCab: const GameAssetDefinition(
      id: idBackhoeCab,
      sourceFilename:
          'backhoe_loader_backhoe_loader_operator_cabin_interior_and_operator_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_operator_cabin_interior_and_operator_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 510,
      height: 512,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeFrontArm: const GameAssetDefinition(
      id: idBackhoeFrontArm,
      sourceFilename:
          'backhoe_loader_backhoe_loader_front_loader_assembly_1_cutout_14.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_front_loader_assembly_1_cutout_14.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 326,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeFrontBucket: const GameAssetDefinition(
      id: idBackhoeFrontBucket,
      sourceFilename:
          'backhoe_loader_backhoe_loader_front_loader_assembly_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_front_loader_assembly_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 365,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeRearBoom: const GameAssetDefinition(
      id: idBackhoeRearBoom,
      sourceFilename:
          'backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_cutout_02.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_cutout_02.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 353,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeRearDipper: const GameAssetDefinition(
      id: idBackhoeRearDipper,
      sourceFilename:
          'backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 298,
      height: 512,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeRearBucket: const GameAssetDefinition(
      id: idBackhoeRearBucket,
      sourceFilename:
          'backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_cutout_03.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_rear_excavator_assembly_parts_cutout_03.png',
      assetType: GameAssetType.excavatorComponent,
      width: 440,
      height: 411,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeFrontWheel: const GameAssetDefinition(
      id: idBackhoeFrontWheel,
      sourceFilename:
          'backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_08.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_08.png',
      assetType: GameAssetType.excavatorComponent,
      width: 285,
      height: 285,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeRearWheel: const GameAssetDefinition(
      id: idBackhoeRearWheel,
      sourceFilename:
          'backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_wheel_tyre_and_driving_animation_system_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 378,
      height: 377,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idBackhoeStabilizer: const GameAssetDefinition(
      id: idBackhoeStabilizer,
      sourceFilename:
          'backhoe_loader_backhoe_loader_stabilizer_and_outrigger_system_parts_cutout_02.png',
      targetAssetPath:
          'assets/images/vehicles/backhoe_loader/components/backhoe_loader_backhoe_loader_stabilizer_and_outrigger_system_parts_cutout_02.png',
      assetType: GameAssetType.excavatorComponent,
      width: 283,
      height: 512,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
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
    idCraneChassis: const GameAssetDefinition(
      id: idCraneChassis,
      sourceFilename:
          'mobile_crane_mobile_crane_truck_road_driving_vehicle_suspension_tyre_contact_crane_deployment_outrigger_setup_boom_movement_working_effects_and_complete_gameplay_animation_states_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_mobile_crane_truck_road_driving_vehicle_suspension_tyre_contact_crane_deployment_outrigger_setup_boom_movement_working_effects_and_complete_gameplay_animation_states_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 185,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneCab: const GameAssetDefinition(
      id: idCraneCab,
      sourceFilename:
          'mobile_crane_mobile_crane_truck_operator_cabin_operator_character_control_consoles_joysticks_seating_windows_mirrors_and_cabin_interaction_animations_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_mobile_crane_truck_operator_cabin_operator_character_control_consoles_joysticks_seating_windows_mirrors_and_cabin_interaction_animations_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 492,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneSuperstructure: const GameAssetDefinition(
      id: idCraneSuperstructure,
      sourceFilename:
          'mobile_crane_mobile_crane_truck_focused_exclusively_on_the_crane_superstructure_revolving_upper_carriage_slewing_ring_rotation_drive_turntable_bearings_and_crane_house_rotation_system_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_mobile_crane_truck_focused_exclusively_on_the_crane_superstructure_revolving_upper_carriage_slewing_ring_rotation_drive_turntable_bearings_and_crane_house_rotation_system_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 262,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneBoomBase: const GameAssetDefinition(
      id: idCraneBoomBase,
      sourceFilename:
          'mobile_crane_yellow_mobile_crane_truck_telescopic_boom_extension_sections_boom_pivot_and_hydraulic_elevation_system_1_cutout_12.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_yellow_mobile_crane_truck_telescopic_boom_extension_sections_boom_pivot_and_hydraulic_elevation_system_1_cutout_12.png',
      assetType: GameAssetType.excavatorComponent,
      width: 512,
      height: 112,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneBoomInner: const GameAssetDefinition(
      id: idCraneBoomInner,
      sourceFilename:
          'mobile_crane_yellow_mobile_crane_truck_telescopic_boom_extension_sections_boom_pivot_and_hydraulic_elevation_system_1_cutout_05.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_yellow_mobile_crane_truck_telescopic_boom_extension_sections_boom_pivot_and_hydraulic_elevation_system_1_cutout_05.png',
      assetType: GameAssetType.excavatorComponent,
      width: 215,
      height: 48,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneHookBlock: const GameAssetDefinition(
      id: idCraneHookBlock,
      sourceFilename:
          'mobile_crane_mobile_crane_truck_main_hoist_winch_system_wire_rope_cable_drum_boom_tip_pulleys_hook_block_and_lifting_animations_1_cutout_15.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_mobile_crane_truck_main_hoist_winch_system_wire_rope_cable_drum_boom_tip_pulleys_hook_block_and_lifting_animations_1_cutout_15.png',
      assetType: GameAssetType.excavatorComponent,
      width: 283,
      height: 477,
      hasAlpha: true,
      qaTier: 'clean',
      metadata: {'asset_identity_status': 'resolved_isolated_part'},
    ),
    idCraneWheel: const GameAssetDefinition(
      id: idCraneWheel,
      sourceFilename: 'mobile_crane_mobile_crane_truck_wheels_tyres_axles_suspension_steering_and_driving_system_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_mobile_crane_truck_wheels_tyres_axles_suspension_steering_and_driving_system_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 110,
      height: 110,
      hasAlpha: true,
      qaTier: 'clean',
    ),
    idCraneOutrigger: const GameAssetDefinition(
      id: idCraneOutrigger,
      sourceFilename: 'mobile_crane_yellow_mobile_crane_truck_outrigger_stabilization_system_telescopic_support_beams_hydraulic_stabilizer_legs_and_ground_pads_1_cutout_01.png',
      targetAssetPath:
          'assets/images/vehicles/mobile_crane/components/mobile_crane_yellow_mobile_crane_truck_outrigger_stabilization_system_telescopic_support_beams_hydraulic_stabilizer_legs_and_ground_pads_1_cutout_01.png',
      assetType: GameAssetType.excavatorComponent,
      width: 80,
      height: 150,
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
}
