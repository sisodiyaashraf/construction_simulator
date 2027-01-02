import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flame/components.dart';
import '../../core/constants/game_constants.dart';
import '../../data/models/excavator_component_metadata.dart';
import '../../data/repositories/game_asset_repository.dart';
import '../components/construction_object/construction_object_component.dart';
import '../components/construction_object/construction_object_layout.dart';
import '../components/construction_object/physics/construction_object_physical_state.dart';
import '../components/construction_object/physics/construction_object_physics_manager.dart';
import '../components/construction_object/physics/object_physical_interaction_state.dart';
import '../components/environment/construction_backdrop.dart';
import '../components/environment/environment_decoration_component.dart';
import '../environment/construction_environment_config.dart';
import '../environment/environment_decoration.dart';
import '../components/environment/ground_component.dart';
import '../components/excavator/excavator_bucket_soil.dart';
import '../components/excavator/attachments/attachment_interaction_controller.dart';
import '../components/excavator/attachments/excavator_attachment_type.dart';
import '../components/excavator/excavator_component.dart';
import '../components/excavator/excavator_pivot_config.dart';
import '../components/excavator/excavator_rig_pose.dart';
import '../components/vehicles/backhoe_loader/backhoe_loader_component.dart';
import '../components/vehicles/cement_mixer/cement_mixer_component.dart';
import '../components/vehicles/dump_truck/dump_truck_component.dart';
import '../components/vehicles/heavy_haul/heavy_haul_component.dart';
import '../components/vehicles/mobile_crane/mobile_crane_component.dart';
import '../components/vehicles/telehandler/telehandler_component.dart';
import '../components/vehicles/vehicle_manager.dart';
import '../components/vehicles/vehicle_registry.dart';
import '../components/vehicles/vehicle_type.dart';
import '../construction_game.dart';
import '../missions/campaign_archive.dart';
import '../missions/campaign_config.dart';
import '../missions/campaign_manager.dart';
import '../missions/objectives/construction_objective_definition.dart';
import '../missions/mission_archive.dart';
import '../missions/mission_config.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_registry.dart';
import '../missions/objectives/construction_objective_type.dart';
import '../missions/mission_zones_component.dart';
import 'terrain/soil_deposit.dart';
import 'terrain/soil_state_archive.dart';
import 'terrain/terrain_component.dart';
import 'terrain/terrain_config.dart';
import 'terrain/terrain_deformation_store.dart';
import 'terrain/terrain_region_archive.dart';
import 'terrain/world_state_archive.dart';

/// Immutable mass-conservation snapshot across terrain, bucket, truck, and soil deposits.
class SoilAccountingSnapshot {
  const SoilAccountingSnapshot({
    required this.totalExcavatedFromTerrain,
    required this.bucketStoredVolume,
    this.truckCargoVolume = 0.0,
    this.backhoeSoilVolume = 0.0,
    required this.bucketRemainingCapacity,
    required this.totalDepositedVolume,
    required this.totalCollectedDuringSession,
    required this.totalDumpedDuringSession,
  });

  final double totalExcavatedFromTerrain;
  final double bucketStoredVolume;
  final double truckCargoVolume;
  final double backhoeSoilVolume;
  final double bucketRemainingCapacity;
  final double totalDepositedVolume;
  final double totalCollectedDuringSession;
  final double totalDumpedDuringSession;

  double get accountedOutputVolume =>
      bucketStoredVolume + truckCargoVolume + backhoeSoilVolume + totalDepositedVolume;

  double get discrepancy =>
      (totalExcavatedFromTerrain - accountedOutputVolume).abs();

  double get collectionDiscrepancy =>
      (totalExcavatedFromTerrain - totalCollectedDuringSession).abs();

  double get dumpDiscrepancy =>
      (totalDepositedVolume - totalDumpedDuringSession).abs();

  bool isConserved({double tolerance = 1e-3}) =>
      discrepancy <= tolerance &&
      collectionDiscrepancy <= tolerance &&
      dumpDiscrepancy <= tolerance;
}

/// The 2D side-view game world for Construction Simulator.
///
/// Integrates seamless continuous horizon backdrop, infinite seeded world-space terrain
/// segments ([TerrainComponent]), articulated Stage 13.3 excavator assembly, and smooth
/// horizontal follow camera.
class ConstructionWorld extends World with HasGameReference<ConstructionGame> {
  ConstructionWorld({
    TerrainConfig terrainConfig = const TerrainConfig(),
    TerrainRegionArchiveBackend? terrainArchiveBackend,
    SoilStateArchiveBackend? soilStateArchiveBackend,
    WorldStateArchiveBackend? worldStateArchiveBackend,
    MissionArchiveBackend? missionArchiveBackend,
    CampaignArchiveBackend? campaignArchiveBackend,
    MissionConfig? missionConfig,
    CampaignConfig? campaignConfig,
  }) : _terrainConfig = terrainConfig,
       _hasCustomArchiveBackend = terrainArchiveBackend != null,
       _hasCustomSoilArchiveBackend = soilStateArchiveBackend != null,
       _hasCustomWorldArchiveBackend = worldStateArchiveBackend != null,
       _hasCustomMissionArchiveBackend = missionArchiveBackend != null,
       _hasCustomCampaignArchiveBackend = campaignArchiveBackend != null,
       _soilStateArchiveBackend =
           soilStateArchiveBackend ?? MemorySoilStateArchive(),
       _worldStateArchiveBackend =
           worldStateArchiveBackend ?? MemoryWorldStateArchive(),
       _missionArchiveBackend = missionArchiveBackend ?? MemoryMissionArchive(),
       _campaignArchiveBackend =
           campaignArchiveBackend ?? MemoryCampaignArchive() {
    _deformationStore = TerrainDeformationStore(
      sampleSpacing: terrainConfig.sampleSpacing,
      maxDigDepth: terrainConfig.maxDigDepth,
      maxStoredSamples: terrainConfig.maxStoredDeformationSamples,
      archiveBackend: terrainArchiveBackend,
    );
    final CampaignConfig resolvedCampaignCfg;
    if (campaignConfig != null) {
      resolvedCampaignCfg = campaignConfig;
    } else if (missionConfig != null) {
      final defaults = MissionRegistry.thirtyLevelCampaignMissions();
      final list = <MissionConfig>[
        missionConfig,
        for (final m in defaults)
          if (m.missionId != missionConfig.missionId) m,
      ];
      resolvedCampaignCfg = CampaignConfig(
        registry: MissionRegistry(missions: list),
      );
    } else {
      resolvedCampaignCfg = CampaignConfig.thirtyLevels();
    }
    _missionManager = MissionManager(
      config: resolvedCampaignCfg.registry.firstMission,
      archiveBackend: _missionArchiveBackend,
    );
    _campaignManager = CampaignManager(
      config: resolvedCampaignCfg,
      missionArchiveBackend: _missionArchiveBackend,
      campaignArchiveBackend: _campaignArchiveBackend,
      missionManager: _missionManager,
      onMissionWorldActivated: _handleMissionWorldActivated,
    );
    _campaignManager.garageStateProvider = () => garageController.toJsonMap();
    _campaignManager.onGarageStateRestored = (raw) {
      garageController.restoreFromJsonMap(raw);
    };
  }

  final GarageStateController garageController = GarageStateController();

  final TerrainConfig _terrainConfig;
  TerrainConfig get _activeTerrainConfig => _terrainConfig.copyWith(
        elevationProfile: _missionManager.config.elevationProfile,
      );
  late TerrainDeformationStore _deformationStore;
  bool _hasCustomArchiveBackend;
  SoilStateArchiveBackend _soilStateArchiveBackend;
  bool _hasCustomSoilArchiveBackend;
  WorldStateArchiveBackend _worldStateArchiveBackend;
  bool _hasCustomWorldArchiveBackend;
  MissionArchiveBackend _missionArchiveBackend;
  bool _hasCustomMissionArchiveBackend;
  CampaignArchiveBackend _campaignArchiveBackend;
  bool _hasCustomCampaignArchiveBackend;
  late final MissionManager _missionManager;
  late final CampaignManager _campaignManager;
  final SoilDepositStore _soilDepositStore = SoilDepositStore();
  ExcavatorBucketSoil? _bucketSoil;
  bool _soilStateDirty = false;
  bool _worldStateDirty = false;
  bool _worldResetInProgress = false;
  double _lastSavedWorldX = GameConstants.defaultExcavatorX;
  double _lastSavedCameraX = 0.0;
  Future<void> _serialPersistenceChain = Future<void>.value();

  bool get hasCustomArchiveBackend => _hasCustomArchiveBackend;
  bool get hasCustomSoilArchiveBackend => _hasCustomSoilArchiveBackend;
  bool get hasCustomWorldArchiveBackend => _hasCustomWorldArchiveBackend;
  bool get hasCustomMissionArchiveBackend => _hasCustomMissionArchiveBackend;
  bool get hasCustomCampaignArchiveBackend => _hasCustomCampaignArchiveBackend;
  TerrainDeformationStore get deformationStore => _deformationStore;
  SoilStateArchiveBackend get soilStateArchiveBackend =>
      _soilStateArchiveBackend;
  WorldStateArchiveBackend get worldStateArchiveBackend =>
      _worldStateArchiveBackend;
  MissionArchiveBackend get missionArchiveBackend => _missionArchiveBackend;
  CampaignArchiveBackend get campaignArchiveBackend => _campaignArchiveBackend;
  MissionManager get missionManager => _missionManager;
  CampaignManager get campaignManager => _campaignManager;
  SoilDepositStore get soilDepositStore => _soilDepositStore;
  bool get isSoilStateDirty => _soilStateDirty;
  bool get isWorldStateDirty => _worldStateDirty;
  bool get isWorldResetInProgress => _worldResetInProgress;

  /// Attaches a resolved persistent [TerrainRegionArchiveBackend] before initial terrain load.
  void attachArchiveBackend(TerrainRegionArchiveBackend backend) {
    if (_initialized) return;
    _hasCustomArchiveBackend = true;
    _deformationStore = TerrainDeformationStore(
      sampleSpacing: _terrainConfig.sampleSpacing,
      maxDigDepth: _terrainConfig.maxDigDepth,
      maxStoredSamples: _terrainConfig.maxStoredDeformationSamples,
      archiveBackend: backend,
    );
  }

  /// Attaches a resolved persistent [SoilStateArchiveBackend] before initial soil hydration.
  void attachSoilArchiveBackend(SoilStateArchiveBackend backend) {
    if (_initialized) return;
    _hasCustomSoilArchiveBackend = true;
    _soilStateArchiveBackend = backend;
  }

  /// Attaches a resolved persistent [WorldStateArchiveBackend] before initial position hydration.
  void attachWorldArchiveBackend(WorldStateArchiveBackend backend) {
    if (_initialized) return;
    _hasCustomWorldArchiveBackend = true;
    _worldStateArchiveBackend = backend;
  }

  /// Attaches a resolved persistent [MissionArchiveBackend] before initial mission hydration.
  void attachMissionArchiveBackend(MissionArchiveBackend backend) {
    if (_initialized) return;
    _hasCustomMissionArchiveBackend = true;
    _missionArchiveBackend = backend;
    _missionManager.attachArchiveBackend(backend);
  }

  /// Attaches a resolved persistent [CampaignArchiveBackend] before initial campaign hydration.
  void attachCampaignArchiveBackend(CampaignArchiveBackend backend) {
    if (_initialized) return;
    _hasCustomCampaignArchiveBackend = true;
    _campaignArchiveBackend = backend;
    _campaignManager.attachArchiveBackend(backend);
  }

  late ConstructionBackdrop backdrop;
  late GroundComponent ground;
  late TerrainComponent terrain;
  late SoilDepositComponent soilDeposits;
  late MissionZonesComponent missionZones;
  late EnvironmentDecorationComponent envSiteProps;
  late EnvironmentDecorationComponent envForeground;
  late SoilPourParticleSystem soilParticles;
  late ExcavatorComponent excavator;
  late ConstructionObjectComponent constructionObjects;
  late final ConstructionObjectPhysicsManager physicsManager =
      ConstructionObjectPhysicsManager(missionManager: _missionManager);

  late DumpTruckComponent dumpTruck;
  late TelehandlerComponent telehandler;
  late BackhoeLoaderComponent backhoeLoader;
  late HeavyHaulComponent heavyHaul;
  late MobileCraneComponent mobileCrane;
  late CementMixerComponent cementMixer;
  late VehicleManager vehicleManager;


  /// Active Stage 16.0 environment, driven entirely by mission config.
  ConstructionEnvironmentConfig get activeEnvironmentConfig =>
      _missionManager.config.environment;
  ConstructionEnvironmentType get activeEnvironmentType =>
      _missionManager.config.environmentType;

  int get renderedDecorationCount =>
      (_envSitePropsReady ? envSiteProps.renderedDecorationCount : 0) +
      (_envForegroundReady ? envForeground.renderedDecorationCount : 0);
  int get decorationCullRefreshCount =>
      (_envSitePropsReady ? envSiteProps.cullRefreshCount : 0) +
      (_envForegroundReady ? envForeground.cullRefreshCount : 0);

  List<({double minX, double maxX})> _environmentClearSpans() {
    final cfg = _missionManager.config;
    return [
      (minX: cfg.excavationZone.minX, maxX: cfg.excavationZone.maxX),
      (minX: cfg.disposalZone.minX, maxX: cfg.disposalZone.maxX),
    ];
  }

  void _syncDecorationSpans(double camCenterX, double viewW) {
    final left = camCenterX - viewW / 2;
    final right = camCenterX + viewW / 2;
    if (_envSitePropsReady) envSiteProps.updateCameraSpan(left, right);
    if (_envForegroundReady) envForeground.updateCameraSpan(left, right);
    if (_constructionObjectsReady) constructionObjects.updateCameraSpan(left, right);
  }

  /// Applies a mission's environment profile to backdrop palette, terrain
  /// skin, and decoration layers. Visual only — terrain heights, deformation,
  /// soil accounting, zones, and archives are untouched.
  void _applyEnvironmentProfile(ConstructionEnvironmentConfig env) {
    backdrop.environment = env;
    if (terrainActive_) terrain.reskinAllSegments();
    if (_envSitePropsReady) {
      envSiteProps
        ..setEnvironment(env)
        ..clearSpans = _environmentClearSpans();
    }
    if (_envForegroundReady) {
      envForeground
        ..setEnvironment(env)
        ..clearSpans = _environmentClearSpans();
    }
    if (_constructionObjectsReady) {
      constructionObjects
        ..setEnvironment(env)
        ..clearSpans = _environmentClearSpans();
    }
  }

  bool _envSitePropsReady = false;
  bool _envForegroundReady = false;
  bool _constructionObjectsReady = false;

  bool terrainActive_ = false;

  double lastRemovedVolumePerUpdate = 0.0;
  double lastDepositedVolumePerUpdate = 0.0;
  double _totalCollectedDuringSession = 0.0;
  double _totalDumpedDuringSession = 0.0;
  Vector2? _prevBucketTipWorld;
  double? _prevBucketAngleDeg;
  int _truckLoadSeq = 0;
  int _truckDumpSeq = 0;

  double get totalCollectedDuringSession => _totalCollectedDuringSession;
  double get totalDumpedDuringSession => _totalDumpedDuringSession;

  late final AttachmentInteractionController attachmentController =
      AttachmentInteractionController(
    excavator: excavator,
    attachmentManager: excavator.attachmentManager,
    missionManager: _missionManager,
  );

  bool equipAttachment(ExcavatorAttachmentType targetType) {
    final tip = excavator.computeBucketTipWorld();
    final groundY = terrainActive_
        ? terrain.getTrackSupportHeightAt(tip.x)
        : excavator.position.y;
    return excavator.attachmentManager.equipAttachment(
      targetType,
      groundY: groundY,
    );
  }

  bool performBreakerAction() {
    final success = attachmentController.performBreakerAction(
      worldX: excavator.position.x,
      reachRadius: 80.0,
    );
    if (success) {
      game.triggerCameraImpactJitter();
    }
    return success;
  }

  bool performGrappleAction() {
    return attachmentController.performGrappleAction(
      worldX: excavator.position.x,
    );
  }

  bool get isInteractionAvailable {
    final worldX = excavator.position.x;
    for (final obj in _missionManager.config.objectives) {
      if (obj.containsPrimaryX(worldX) || obj.containsSecondaryX(worldX)) {
        return true;
      }
    }
    return false;
  }

  bool performContextualInteraction() {
    if (excavator.attachmentManager.isBreakerActive) {
      return performBreakerAction();
    }
    if (excavator.attachmentManager.isGrappleActive) {
      return performGrappleAction();
    }

    final worldX = excavator.position.x;

    for (final obj in _missionManager.config.objectives) {
      switch (obj.type) {
        case ConstructionObjectiveType.materialTransport:
          if (excavator.carriedMaterialType == null && obj.containsPrimaryX(worldX)) {
            final objId = obj.targetObjectId ?? 'pipe_01';
            excavator.carriedMaterialType = obj.targetObjectType ?? 'concretePipe';
            _missionManager.recordPickup(
              objectId: objId,
              objectType: obj.targetObjectType ?? 'concretePipe',
              worldX: worldX,
            );
            return true;
          } else if (excavator.carriedMaterialType != null && obj.containsSecondaryX(worldX)) {
            final objId = obj.targetObjectId ?? 'pipe_01';
            final deliveredType = excavator.carriedMaterialType!;
            excavator.carriedMaterialType = null;
            _missionManager.recordDelivery(
              objectId: objId,
              objectType: deliveredType,
              worldX: worldX,
            );
            return true;
          }

        case ConstructionObjectiveType.obstacleClearing:
          if (obj.containsPrimaryX(worldX)) {
            final objId = obj.targetObjectId ?? 'rubble_01';
            _missionManager.recordDebrisClear(
              objectId: objId,
              objectType: obj.targetObjectType ?? 'concreteRubble',
              worldX: worldX,
            );
            return true;
          }

        case ConstructionObjectiveType.roadbedPreparation:
          if (obj.containsPrimaryX(worldX)) {
            _missionManager.recordRoadbedPrep(
              effortAmount: 25.0,
              worldX: worldX,
            );
            return true;
          }

        case ConstructionObjectiveType.precisionPlacement:
          if (excavator.carriedMaterialType == null && obj.containsPrimaryX(worldX)) {
            final objId = obj.targetObjectId ?? 'rebar_grid_01';
            excavator.carriedMaterialType = obj.targetObjectType ?? 'rebarBundle';
            _missionManager.recordPickup(
              objectId: objId,
              objectType: obj.targetObjectType ?? 'rebarBundle',
              worldX: worldX,
            );
            return true;
          } else if (excavator.carriedMaterialType != null && obj.containsSecondaryX(worldX)) {
            final objId = obj.targetObjectId ?? 'rebar_grid_01';
            final placedType = excavator.carriedMaterialType!;
            excavator.carriedMaterialType = null;
            _missionManager.recordPrecisionPlace(
              objectId: objId,
              objectType: placedType,
              worldX: worldX,
            );
            return true;
          }

        case ConstructionObjectiveType.excavation:
          break;
      }
    }
    return false;
  }

  ConstructionObjectiveDefinition? _objBySuffix(String suffix) {
    for (final obj in _missionManager.config.objectives) {
      if (obj.id.endsWith(suffix)) return obj;
    }
    return null;
  }

  /// Registers mission-specific interactive physical objects cleanly (used on load,
  /// mission switch, and world reset).
  void _registerObjectsForMission(MissionConfig cfg) {
    physicsManager.clearAll();
    if (cfg.assignedVehicle == VehicleType.telehandler) {
      final brickDef = cfg.objectives
          .where((o) => o.id.endsWith('_4_pickup_ground'))
          .firstOrNull;
      final brickX = cfg.missionNumber == 5
          ? 1000.0
          : (brickDef != null
              ? ((brickDef.minX ?? 1000.0) + (brickDef.maxX ?? 1000.0)) * 0.5
              : 1000.0);
      final rebarDef = cfg.objectives
          .where((o) => o.id.endsWith('_7_precision_rebar'))
          .firstOrNull;
      final rebarX = cfg.missionNumber == 5
          ? 2600.0
          : (rebarDef != null
              ? ((rebarDef.minX ?? 2600.0) + (rebarDef.maxX ?? 2600.0)) * 0.5
              : 2600.0);
      physicsManager.registerObject(ConstructionObjectPhysicalState(
        id: 'brick_pallet_01',
        type: 'brickPallet',
        worldX: brickX,
        groundY: terrainActive_
            ? terrain.getTrackSupportHeightAt(brickX)
            : GameConstants.groundSurfaceY,
        width: 60.0,
        height: 40.0,
        isBreakable: false,
        isGrippable: true,
      ));
      physicsManager.registerObject(ConstructionObjectPhysicalState(
        id: 'rebar_grid_01',
        type: 'rebarBundle',
        worldX: rebarX,
        groundY: terrainActive_
            ? terrain.getTrackSupportHeightAt(rebarX)
            : GameConstants.groundSurfaceY,
        width: 70.0,
        height: 36.0,
        isBreakable: false,
        isGrippable: true,
      ));
    } else if (cfg.assignedVehicle == VehicleType.heavyHaul) {
      final loadDef = cfg.objectives
          .where((o) => o.id.endsWith('_2_load_equipment'))
          .firstOrNull;
      final cargoX = cfg.missionNumber == 7
          ? 1150.0
          : (loadDef?.minX != null ? loadDef!.minX! + 250.0 : 1150.0);
      physicsManager.registerObject(ConstructionObjectPhysicalState(
        id: 'heavy_excavator_cargo',
        type: 'equipment',
        worldX: cargoX,
        groundY: terrainActive_
            ? terrain.getTrackSupportHeightAt(cargoX)
            : GameConstants.groundSurfaceY,
        width: 80.0,
        height: 50.0,
        isBreakable: false,
        isGrippable: true,
      ));
    } else if (cfg.assignedVehicle == VehicleType.mobileCrane) {
      final attachDef = cfg.objectives
          .where((o) => o.id.endsWith('_4_attach_load'))
          .firstOrNull;
      final beamX = cfg.missionNumber == 8
          ? 1750.0
          : (attachDef != null
              ? ((attachDef.minX ?? 1750.0) + (attachDef.maxX ?? 1750.0)) * 0.5
              : 1750.0);
      physicsManager.registerObject(ConstructionObjectPhysicalState(
        id: 'steel_beam_01',
        type: 'steelBeam',
        worldX: beamX,
        groundY: terrainActive_
            ? terrain.getTrackSupportHeightAt(beamX)
            : GameConstants.groundSurfaceY,
        width: 110.0,
        height: 32.0,
        isBreakable: false,
        isGrippable: true,
      ));
    }

    for (final obj in cfg.objectives) {
      if (obj.targetObjectId != null &&
          physicsManager.getObject(obj.targetObjectId!) == null) {
        final cx = ((obj.minX ?? 0.0) + (obj.maxX ?? 0.0)) * 0.5;
        physicsManager.registerObject(ConstructionObjectPhysicalState(
          id: obj.targetObjectId!,
          type: obj.targetObjectType ?? 'concreteRubble',
          worldX: cx,
          groundY: terrainActive_
              ? terrain.getTrackSupportHeightAt(cx)
              : GameConstants.groundSurfaceY,
          width: 40.0,
          height: 40.0,
          isBreakable: obj.type == ConstructionObjectiveType.obstacleClearing,
          isGrippable: obj.type == ConstructionObjectiveType.materialTransport ||
              obj.type == ConstructionObjectiveType.precisionPlacement,
        ));
      }
    }
  }

  /// Transfers soil cleanly from Excavator bucket to Dump Truck cargo bed without soil loss.
  bool transferSoilFromBucketToTruck() {
    if (_bucketSoil == null || !_bucketSoil!.hasSoil) return false;
    if (dumpTruck.bedAngleRad > 0.25) return false;
    final bucketTip = excavator.computeBucketTipWorld();
    final truckCenter = dumpTruck.position;
    final dist = (bucketTip - Vector2(truckCenter.x, truckCenter.y - 60)).length;
    if (dist > 260.0) return false;

    final toTransfer = _bucketSoil!.currentVolume;
    final accepted = dumpTruck.loadCargo(
      toTransfer,
      materialType: _bucketSoil!.category.name,
    );
    if (accepted > 0.0) {
      _bucketSoil!.remove(accepted);
      _soilStateDirty = true;
      soilParticles.emitForTransfer(
        mouthWorld: Vector2(bucketTip.x, bucketTip.y),
        transferredVolume: accepted,
        groundY: truckCenter.y - 52.0,
        initialVx: dumpTruck.linearVelocity,
      );
      final receiveObj = _objBySuffix('_2_receive_cargo');
      _missionManager.recordPickup(
        objectId: 'dt_load_${++_truckLoadSeq}',
        objectType: 'soil',
        worldX: dumpTruck.position.x,
        amount: accepted,
        targetObjectiveId: receiveObj?.id ?? 'm4_obj_2_receive_cargo',
      );
      return true;
    }
    return false;
  }

  /// Discharges soil from raised Dump Truck bed onto real ground deposits cleanly.
  double unloadDumpTruckCargo(double dt) {
    if (!dumpTruck.isReadyToUnload) return 0.0;
    final safeDt = dt.clamp(0.0, 0.05);
    if (safeDt <= 0.0) return 0.0;

    final requested = math.min(
      dumpTruck.cargoVolume,
      DumpTruckComponent.bedUnloadRatePerSec * safeDt,
    );
    final discharged = dumpTruck.unloadCargo(requested);
    if (discharged <= 0.0) return 0.0;

    final pourWorld = dumpTruck.computeRearDischargeWorld();
    final groundAtPour = terrain.getGroundHeightAt(pourWorld.x);
    final deposit = _soilDepositStore.addDeposit(
      worldX: pourWorld.x,
      baseGroundY: groundAtPour,
      groundRelativeOffset:
          groundAtPour - terrain.generator.evaluateSurfaceY(pourWorld.x),
      volume: discharged,
      category: SoilCategory.mixed,
    );
    if (deposit != null) {
      _totalDumpedDuringSession += discharged;
      lastDepositedVolumePerUpdate = discharged;
      _soilStateDirty = true;
      soilParticles.emitForTransfer(
        mouthWorld: pourWorld,
        transferredVolume: discharged,
        groundY: groundAtPour,
        initialVx: dumpTruck.linearVelocity,
      );
      final unloadObj = _objBySuffix('_4_unload_dump');
      _missionManager.recordDelivery(
        objectId: 'dt_dump_${++_truckDumpSeq}',
        objectType: 'soil',
        worldX: dumpTruck.position.x,
        amount: discharged,
        targetObjectiveId: unloadObj?.id ?? 'm4_obj_4_unload_dump',
      );
    }
    return discharged;
  }

  /// Executes genuine Telehandler fork pickup/placement interaction.
  bool performTelehandlerInteract() {
    final th = telehandler;
    final forkTip = th.computeForkTipWorld();
    final groundAtFork = terrain.getTrackSupportHeightAt(forkTip.x);

    if (!th.isCarryingPayload) {
      // Boom must not be pitched excessively high for ground pickup, and forks
      // must not be tilted steeply downward.
      if (th.boomPitchRad > 0.35 || th.forkTiltRad < -0.25) return false;

      final brick = physicsManager.getObject('brick_pallet_01');
      final rebar = physicsManager.getObject('rebar_grid_01');
      final tracker = _missionManager.mission.objectiveTracker;

      final alignObj = _objBySuffix('_3_fork_align');
      final pickupObj = _objBySuffix('_4_pickup_ground');
      final scaffoldObj = _objBySuffix('_6_place_scaffold');
      final rebarObj = _objBySuffix('_7_precision_rebar');
      ConstructionObjectPhysicalState? target;
      String? targetObjId;
      if (brick != null &&
          !brick.isPlaced &&
          !brick.isCarried &&
          alignObj != null &&
          pickupObj != null &&
          tracker.isObjectiveCompleted(alignObj.id) &&
          (forkTip.x - brick.worldX).abs() <= 140.0) {
        target = brick;
        targetObjId = pickupObj.id;
      } else if (rebar != null &&
          !rebar.isPlaced &&
          !rebar.isCarried &&
          scaffoldObj != null &&
          rebarObj != null &&
          tracker.isObjectiveCompleted(scaffoldObj.id) &&
          (forkTip.x - rebar.worldX).abs() <= 140.0) {
        target = rebar;
        targetObjId = rebarObj.id;
      }

      if (target == null) return false;

      final carried = target.copyWith(
        interactionState: ObjectPhysicalInteractionState.carried,
      );
      physicsManager.restoreStates({carried.id: carried});
      th.carriedPayload = carried;
      _soilStateDirty = true;
      _missionManager.recordPickup(
        objectId: carried.id,
        objectType: carried.type,
        worldX: carried.worldX,
        targetObjectiveId: targetObjId,
      );
      return true;
    }

    // PLACEMENT / RELEASE
    final item = th.carriedPayload!;
    final tracker = _missionManager.mission.objectiveTracker;
    String? placeObjId;
    double? validWorldX;

    if (item.id == 'brick_pallet_01') {
      final def = _objBySuffix('_6_place_scaffold') ??
          _missionManager.config.objectives.first;
      final transportObj = _objBySuffix('_5_transport_route');
      final elevated = th.boomPitchRad >= 0.18 || forkTip.y <= groundAtFork - 95.0;
      if (!elevated) return false;
      if (transportObj != null &&
          !tracker.isObjectiveCompleted(transportObj.id)) {
        return false;
      }
      if (def.containsSecondaryX(forkTip.x)) {
        validWorldX = forkTip.x;
      } else if (def.containsSecondaryX(th.position.x)) {
        validWorldX = th.position.x;
      } else {
        return false;
      }
      placeObjId = def.id;
    } else if (item.id == 'rebar_grid_01') {
      final def = _objBySuffix('_7_precision_rebar') ??
          _missionManager.config.objectives.first;
      if (def.containsSecondaryX(forkTip.x)) {
        validWorldX = forkTip.x;
      } else if (def.containsSecondaryX(th.position.x)) {
        validWorldX = th.position.x;
      } else {
        return false;
      }
      placeObjId = def.id;
    } else {
      return false;
    }

    final placed = item.copyWith(
      worldX: validWorldX,
      groundY: groundAtFork,
      interactionState: ObjectPhysicalInteractionState.placed,
    );
    physicsManager.restoreStates({placed.id: placed});
    th.carriedPayload = null;
    _soilStateDirty = true;
    _missionManager.recordPrecisionPlace(
      objectId: placed.id,
      objectType: placed.type,
      worldX: validWorldX,
      targetObjectiveId: placeObjId,
    );
    return true;
  }

  /// Executes genuine Heavy Haul equipment loading onto deployed Lowboy deck.
  bool performHeavyHaulLoadEquipment() {
    final hh = heavyHaul;
    if (!hh.isRampFullyDeployed || hh.isCargoLoaded) return false;
    final tracker = _missionManager.mission.objectiveTracker;
    final depotObj = _objBySuffix('_1_position_depot');
    final loadObj = _objBySuffix('_2_load_equipment');
    if (depotObj != null && !tracker.isObjectiveCompleted(depotObj.id)) {
      return false;
    }

    final cargo = physicsManager.getObject('heavy_excavator_cargo');
    if (cargo == null || cargo.isDelivered || cargo.isCarried) return false;

    final deckX = hh.computeLowboyDeckWorld().x;
    if ((deckX - cargo.worldX).abs() > 340.0 &&
        (hh.position.x - cargo.worldX).abs() > 340.0) {
      return false;
    }

    final carried = cargo.copyWith(
      interactionState: ObjectPhysicalInteractionState.carried,
    );
    if (!hh.loadEquipmentCargo(carried)) return false;
    physicsManager.restoreStates({carried.id: carried});
    _soilStateDirty = true;
    _missionManager.recordPickup(
      objectId: carried.id,
      objectType: carried.type,
      worldX: hh.position.x,
      targetObjectiveId: loadObj?.id ?? 'm7_obj_2_load_equipment',
    );
    return true;
  }

  /// Executes genuine Heavy Haul equipment unloading after tie-downs are released
  /// and ramps are lowered inside the delivery zone.
  bool performHeavyHaulUnloadEquipment() {
    final hh = heavyHaul;
    if (!hh.isCargoLoaded || hh.isCargoSecured || !hh.isRampFullyDeployed) {
      return false;
    }
    final tracker = _missionManager.mission.objectiveTracker;
    final transportObj = _objBySuffix('_4_transport_route');
    if (transportObj != null && !tracker.isObjectiveCompleted(transportObj.id)) {
      return false;
    }

    final def = _objBySuffix('_5_unload_delivery') ??
        _missionManager.config.objectives.first;
    if (!def.containsSecondaryX(hh.position.x)) return false;

    final carried = hh.carriedEquipment ?? physicsManager.getObject('heavy_excavator_cargo');
    if (!hh.unloadEquipmentCargo()) return false;

    final deckX = hh.computeLowboyDeckWorld().x;
    final groundY = terrain.getTrackSupportHeightAt(deckX);
    if (carried != null) {
      final delivered = carried.copyWith(
        worldX: deckX,
        groundY: groundY,
        interactionState: ObjectPhysicalInteractionState.delivered,
      );
      physicsManager.restoreStates({delivered.id: delivered});
    }
    _soilStateDirty = true;
    _missionManager.recordDelivery(
      objectId: carried?.id ?? 'heavy_excavator_cargo',
      objectType: carried?.type ?? 'equipment',
      worldX: hh.position.x,
      targetObjectiveId: def.id,
    );
    return true;
  }

  /// Executes genuine Mobile Crane hook attach / release action.
  bool performMobileCraneHookAction() {
    final mc = mobileCrane;
    final hookTip = mc.computeHookTipWorld();
    final tracker = _missionManager.mission.objectiveTracker;

    if (!mc.isCarryingCargo) {
      if (!mc.isOutriggerDeployed || mc.cableLengthPx <= 60.0) return false;
      final slewObj = _objBySuffix('_3_slew_lower_hook');
      final attachObj = _objBySuffix('_4_attach_load');
      if (slewObj != null && !tracker.isObjectiveCompleted(slewObj.id)) {
        return false;
      }

      final beam = physicsManager.getObject('steel_beam_01');
      if (beam == null || beam.isPlaced || beam.isCarried) return false;
      if ((hookTip.x - beam.worldX).abs() > 260.0) return false;

      final carried = beam.copyWith(
        interactionState: ObjectPhysicalInteractionState.carried,
      );
      physicsManager.restoreStates({carried.id: carried});
      mc.suspendedCargo = carried;
      _soilStateDirty = true;
      _missionManager.recordPickup(
        objectId: carried.id,
        objectType: carried.type,
        worldX: beam.worldX,
        targetObjectiveId: attachObj?.id ?? 'm8_obj_4_attach_load',
      );
      return true;
    }

    // Release / Precision Place at erection zone
    if (mc.cableLengthPx <= 60.0) return false;
    final transportObj = _objBySuffix('_5_transport_beam');
    if (transportObj != null &&
        !tracker.isObjectiveCompleted(transportObj.id)) {
      return false;
    }
    final def = _objBySuffix('_6_place_erection') ??
        _missionManager.config.objectives.first;
    final double? validWorldX;
    if (def.containsSecondaryX(hookTip.x)) {
      validWorldX = hookTip.x;
    } else if (def.containsSecondaryX(mc.position.x)) {
      validWorldX = mc.position.x;
    } else {
      return false;
    }

    final cargo = mc.suspendedCargo!;
    final placed = cargo.copyWith(
      worldX: validWorldX,
      groundY: terrain.getTrackSupportHeightAt(validWorldX),
      interactionState: ObjectPhysicalInteractionState.placed,
    );
    physicsManager.restoreStates({placed.id: placed});
    mc.suspendedCargo = null;
    _soilStateDirty = true;
    _missionManager.recordPrecisionPlace(
      objectId: placed.id,
      objectType: placed.type,
      worldX: validWorldX,
      targetObjectiveId: def.id,
    );
    return true;
  }

  /// Returns complete cross-system soil conservation metrics across terrain, bucket, truck, backhoe, and deposits.
  SoilAccountingSnapshot getSoilAccounting() {
    final stored = _bucketSoil?.currentVolume ?? 0.0;
    final remaining = _bucketSoil?.remainingCapacity ?? 0.0;
    final truckCargo = dumpTruck.cargoVolume;
    final backhoeSoil = backhoeLoader.frontSoilVolume + backhoeLoader.rearSoilVolume;
    return SoilAccountingSnapshot(
      totalExcavatedFromTerrain: _deformationStore.totalExcavatedVolume,
      bucketStoredVolume: stored,
      truckCargoVolume: truckCargo,
      backhoeSoilVolume: backhoeSoil,
      bucketRemainingCapacity: remaining,
      totalDepositedVolume: _soilDepositStore.totalDepositedVolume,
      totalCollectedDuringSession: _totalCollectedDuringSession,
      totalDumpedDuringSession: _totalDumpedDuringSession,
    );
  }

  bool _initialized = false;
  final Completer<void> _readyCompleter = Completer<void>();
  ExcavatorComponentsManifest? _manifest;

  bool get isReady => _initialized;

  /// Completes once [onLoad] has hydrated every archive (terrain, soil, world,
  /// mission, campaign) and mounted the world components. Tests await this
  /// deterministic signal instead of guessing a fixed pump/iteration budget.
  Future<void> get readyFuture => _readyCompleter.future;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    if (!_worldStateArchiveBackend.isInitialized) {
      await _worldStateArchiveBackend.initialize();
    }
    if (!_deformationStore.archiveBackend.isInitialized) {
      await _deformationStore.initializeArchive();
    }
    if (!_soilStateArchiveBackend.isInitialized) {
      await _soilStateArchiveBackend.initialize();
    }
    if (!_missionArchiveBackend.isInitialized) {
      await _missionArchiveBackend.initialize();
    }
    if (!_campaignArchiveBackend.isInitialized) {
      await _campaignArchiveBackend.initialize();
    }

    // Complete any interrupted RESET WORLD transaction deterministically BEFORE mounting world!
    if (_worldStateArchiveBackend.requiresResetRecovery) {
      await _deformationStore.archiveBackend.purgePersistedArchive();
      _deformationStore.clear();
      await _soilStateArchiveBackend.purgeAndAdvanceGeneration(
        _worldStateArchiveBackend.activeGeneration,
      );
      await _missionArchiveBackend.purgeAndAdvanceGeneration(
        _worldStateArchiveBackend.activeGeneration,
      );
      await _campaignArchiveBackend.purgeAndAdvanceGeneration(
        _worldStateArchiveBackend.activeGeneration,
      );
      await _worldStateArchiveBackend.commitResetTransaction();
    } else {
      _soilStateArchiveBackend.setAcceptedGeneration(
        _worldStateArchiveBackend.activeGeneration,
      );
      _missionArchiveBackend.setAcceptedGeneration(
        _worldStateArchiveBackend.activeGeneration,
      );
      _campaignArchiveBackend.setAcceptedGeneration(
        _worldStateArchiveBackend.activeGeneration,
      );
      _deformationStore.migrateLegacySharpTrenches();
    }

    if (game.autoPreload) {
      _manifest = await game.assetRepository.loadComponentManifest();
    } else {
      _manifest = game.assetRepository.cachedComponentManifest;
    }

    final restoredWorld = _worldStateArchiveBackend.loadedSnapshot;
    final initialX = restoredWorld != null
        ? restoredWorld.excavatorWorldX
              .clamp(GameConstants.worldMinX, GameConstants.worldMaxX)
              .toDouble()
        : GameConstants.defaultExcavatorX;
    final initialCamX = restoredWorld != null
        ? (game.config.cameraFollowEnabled
              ? initialX.clamp(
                  GameConstants.cameraMinX,
                  GameConstants.cameraMaxX,
                )
              : restoredWorld.cameraX.clamp(
                  GameConstants.cameraMinX,
                  GameConstants.cameraMaxX,
                ))
        : 0.0;
    game.camera.viewfinder.position = Vector2(
      initialCamX,
      game.camera.viewfinder.position.y,
    );

    final scene = _resolveCachedSprites();
    final hasPanoramicBackdrop = scene.backdropSprite != null;

    backdrop = ConstructionBackdrop(
      backdropSprite: scene.backdropSprite,
      isFullPanoramicScene: hasPanoramicBackdrop,
      parallaxImages: game.assetRepository.getParallaxImages(
        game.assetRepository.environmentImages,
      ),
    );
    backdrop.updateCameraSpan(initialCamX, game.currentLogicalViewportWidth);
    await add(backdrop);

    terrain = TerrainComponent(
      config: _activeTerrainConfig,
      deformationStore: _deformationStore,
      showSegmentDebug: game.config.showTerrainDebug,
      showDiggingDebug: game.config.showDiggingDebug,
      surfaceProfileProvider: () => activeEnvironmentConfig.terrainProfile,
      terrainTextureResolver: (profile) =>
          game.assetRepository.getEnvironmentGroundImage(
            game.assetRepository.environmentImages,
            profile,
          ),
    );

    terrain.updateTerrainForViewport(
      cameraCenterX: initialCamX,
      viewportWidth: game.currentLogicalViewportWidth,
      excavatorX: initialX,
      force: true,
    );
    await add(terrain);
    terrainActive_ = true;

    // Preserve GroundComponent as lightweight ground-line overlay above terrain strata
    ground = GroundComponent(
      backdropProvidesGround: true,
      showGroundContactLine: game.config.showGroundContact,
      priority: 2,
    );
    await add(ground);

    _bucketSoil ??= ExcavatorBucketSoil(
      maxCapacity: game.config.bucketCapacity,
    );
    final restoredSoil = _soilStateArchiveBackend.loadedSnapshot;
    if (restoredSoil != null &&
        restoredSoil.worldGeneration ==
            _worldStateArchiveBackend.activeGeneration) {
      _bucketSoil!.restoreState(
        volume: restoredSoil.bucketVolume,
        capacity: game.config.bucketCapacity,
        soilCategory: restoredSoil.bucketCategory,
      );
      _soilDepositStore.restoreDeposits(
        deposits: restoredSoil.deposits,
        nextDepositSeq: restoredSoil.nextDepositSeq,
        cumulativeAddedVolume: restoredSoil.cumulativeAddedVolume,
        evaluateReferenceSurfaceY: terrain.generator.evaluateSurfaceY,
      );
      _totalCollectedDuringSession = restoredSoil.totalCollectedTracked;
      _totalDumpedDuringSession = restoredSoil.totalDumpedTracked;
      if (restoredSoil.bucketVolume > _bucketSoil!.maxCapacity ||
          _soilDepositStore.compactionCount > 0) {
        _soilStateDirty = true;
      }
    }

    soilDeposits = SoilDepositComponent(
      store: _soilDepositStore,
      showDebug: game.config.showSoilDebug,
      priority: 3,
    );
    soilDeposits.updateCameraSpan(
      initialCamX,
      game.currentLogicalViewportWidth,
    );
    await add(soilDeposits);

    _campaignManager.restoreFromArchives(
      activeGeneration: _worldStateArchiveBackend.activeGeneration,
      legacyMissionSnapshot: _missionArchiveBackend.loadedSnapshot,
      currentBucketSoilVolume: _bucketSoil!.currentVolume,
    );
    // Stage 16.0 environment layers, selected by restored mission config:
    // site props (priority 3, before deposits/zones/excavator) and low
    // foreground detail (priority 7). Decorations never affect gameplay.
    final env = activeEnvironmentConfig;
    backdrop.environment = env;
    terrain.reskinAllSegments();
    envSiteProps = EnvironmentDecorationComponent(
      environment: env,
      layout: EnvironmentDecorationLayout(env),
      objectImages: game.assetRepository.getEnvironmentObjectImages(
        game.assetRepository.environmentImages,
      ),
      priority: 3,
    )..clearSpans = _environmentClearSpans();
    _envSitePropsReady = true;
    _syncDecorationSpans(initialCamX, game.currentLogicalViewportWidth);
    await add(envSiteProps);
    envForeground = EnvironmentDecorationComponent(
      environment: env,
      layout: EnvironmentDecorationLayout(env),
      priority: 7,
    )..clearSpans = _environmentClearSpans();
    _envForegroundReady = true;
    _syncDecorationSpans(initialCamX, game.currentLogicalViewportWidth);
    await add(envForeground);
    constructionObjects = ConstructionObjectComponent(
      environment: env,
      layout: ConstructionObjectLayout(env),
      priority: 5,
    )..clearSpans = _environmentClearSpans();
    constructionObjects.physicsManager = physicsManager;
    _constructionObjectsReady = true;
    _syncDecorationSpans(initialCamX, game.currentLogicalViewportWidth);
    await add(constructionObjects);

    _registerObjectsForMission(_missionManager.config);
    if (restoredSoil != null &&
        restoredSoil.worldGeneration ==
            _worldStateArchiveBackend.activeGeneration &&
        restoredSoil.physicsObjects.isNotEmpty) {
      final restoredObjMap = <String, ConstructionObjectPhysicalState>{};
      for (final raw in restoredSoil.physicsObjects) {
        try {
          final st = ConstructionObjectPhysicalState.fromJson(raw);
          restoredObjMap[st.id] = st;
        } catch (_) {}
      }
      if (restoredObjMap.isNotEmpty) {
        physicsManager.restoreStates(restoredObjMap);
      }
    }
    missionZones = MissionZonesComponent(
      missionManager: _missionManager,
      physicsManager: physicsManager,
      isObjectTransitioningInVehicle: (id) =>
          id == 'heavy_excavator_cargo' && heavyHaul.isCargoTransitioning,
      priority: 4,
    );
    await add(missionZones);

    soilParticles = SoilPourParticleSystem(priority: 6);
    await add(soilParticles);
    await add(_DetachedAttachmentsLayer(worldRef: this, priority: 4));

    final initialSupportY = terrain.getTrackSupportHeightAt(initialX);

    excavator = _buildExcavator(scene, initialX: initialX);
    await add(excavator);

    final dumpTruckSprites = _resolveDumpTruckSprites();
    dumpTruck = DumpTruckComponent(
      position: Vector2(initialX, initialSupportY),
      componentSprites: dumpTruckSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(dumpTruck);

    final telehandlerSprites = _resolveTelehandlerSprites();
    telehandler = TelehandlerComponent(
      position: Vector2(initialX, initialSupportY),
      componentSprites: telehandlerSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(telehandler);

    final backhoeSprites = _resolveBackhoeLoaderSprites();
    backhoeLoader = BackhoeLoaderComponent(
      position: Vector2(initialX, initialSupportY),
      componentSprites: backhoeSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(backhoeLoader);

    final heavyHaulSprites = _resolveHeavyHaulSprites();
    heavyHaul = HeavyHaulComponent(
      position: Vector2(initialX, initialSupportY),
      componentSprites: heavyHaulSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(heavyHaul);

    final craneSprites = _resolveMobileCraneSprites();
    mobileCrane = MobileCraneComponent(
      position: Vector2(initialX, initialSupportY),
      componentSprites: craneSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(mobileCrane);

    final cmxSprites = _resolveCementMixerSprites();
    cementMixer = CementMixerComponent(
      position: Vector2(initialX, initialSupportY),
      componentSprites: cmxSprites,
    );
    await add(cementMixer);

    vehicleManager = VehicleManager(
      excavator: excavator,
      dumpTruck: dumpTruck,
      telehandler: telehandler,
      backhoeLoader: backhoeLoader,
      heavyHaul: heavyHaul,
      mobileCrane: mobileCrane,
      cementMixer: cementMixer,
    );

    final activeConfig = _missionManager.config;
    final missionDefaultVehicle = activeConfig.resolvedAssignedVehicle;
    final requiredVehicles = activeConfig.requiredSceneVehicles;
    final sceneVisible = game.config.developerDebugMode
        ? VehicleType.values.toSet()
        : requiredVehicles;

    var activeTargetVehicle = missionDefaultVehicle;
    final savedStates = restoredSoil != null &&
            restoredSoil.worldGeneration ==
                _worldStateArchiveBackend.activeGeneration
        ? restoredSoil.vehicleStates
        : const <String, dynamic>{};

    if (restoredSoil != null &&
        restoredSoil.worldGeneration ==
            _worldStateArchiveBackend.activeGeneration) {
      dumpTruck.setCargoState(restoredSoil.truckCargoVolume);
      dumpTruck.setBedAngle(restoredSoil.truckBedAngleRad);
      _restoreSavedVehicleStates(savedStates);
      final parsedSavedVeh = VehicleManager.parseVehicleType(
        restoredSoil.activeVehicleType,
      );
      if (savedStates.isNotEmpty && requiredVehicles.contains(parsedSavedVeh)) {
        activeTargetVehicle = parsedSavedVeh;
      }
    }

    // Apply mission-designated spawn X for any vehicle lacking an independent
    // saved coordinate in this generation (never collapsing all vehicles onto one X).
    for (final vType in VehicleType.values) {
      final comp = _getVehicleComponent(vType);
      final idKey = '${VehicleRegistry.idForType(vType)}_x';
      if (!savedStates.containsKey(idKey)) {
        final double defaultX;
        if (requiredVehicles.contains(vType)) {
          if (vType == activeTargetVehicle &&
              savedStates.isEmpty &&
              restoredWorld != null) {
            defaultX = initialX;
          } else {
            defaultX = activeConfig.spawnXForVehicle(vType);
          }
        } else {
          defaultX = VehicleRegistry.definitionForType(vType).defaultSpawnX;
        }
        comp.position.x = defaultX.clamp(
          GameConstants.worldMinX,
          GameConstants.worldMaxX,
        );
      }
      final groundHeight = terrain.getTrackSupportHeightAt(comp.position.x);
      _setVehicleGroundHeight(comp, groundHeight);
    }

    if (restoredWorld != null &&
        (!savedStates.containsKey(
              '${VehicleRegistry.idForType(activeTargetVehicle)}_x',
            ) ||
            restoredSoil == null ||
            VehicleManager.parseVehicleType(restoredSoil.activeVehicleType) ==
                activeTargetVehicle)) {
      final activeComp = _getVehicleComponent(activeTargetVehicle);
      activeComp.position.x = initialX;
      _setVehicleGroundHeight(
        activeComp,
        terrain.getTrackSupportHeightAt(initialX),
      );
    }

    vehicleManager.selectVehicle(
      activeTargetVehicle,
      visibleVehicles: sceneVisible,
    );
    _syncVehicleMountingFor(sceneVisible);

    final activeWorldX = vehicleManager.activeVehicleWorldX;
    final resolvedCamX = game.config.cameraFollowEnabled
        ? activeWorldX.clamp(
            GameConstants.cameraMinX,
            GameConstants.cameraMaxX,
          )
        : initialCamX;
    if ((resolvedCamX - game.camera.viewfinder.position.x).abs() > 0.1) {
      game.camera.viewfinder.position = Vector2(
        resolvedCamX,
        game.camera.viewfinder.position.y,
      );
      backdrop.updateCameraSpan(resolvedCamX, game.currentLogicalViewportWidth);
      terrain.updateTerrainForViewport(
        cameraCenterX: resolvedCamX,
        viewportWidth: game.currentLogicalViewportWidth,
        excavatorX: activeWorldX,
        force: true,
      );
      soilDeposits.updateCameraSpan(
        resolvedCamX,
        game.currentLogicalViewportWidth,
      );
      _syncDecorationSpans(resolvedCamX, game.currentLogicalViewportWidth);
    }

    _lastSavedWorldX = activeWorldX;
    _lastSavedCameraX = resolvedCamX;
    _worldStateDirty = false;
    _initialized = true;
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.complete();
    }
  }

  /// Assigned primary vehicle for the currently selected campaign mission.
  VehicleType get expectedVehicleForActiveMission =>
      _missionManager.config.resolvedAssignedVehicle;

  /// Synchronizes active & visible fleet vehicles with the active mission rules.
  /// Companions declared by the mission (e.g. Level 4 Excavator alongside Dump
  /// Truck) remain simultaneously mounted and visible while switching.
  void syncVehicleForActiveMission() {
    if (!_initialized) return;
    final cfg = _missionManager.config;
    if (terrain.config.elevationProfile != cfg.elevationProfile) {
      applyConfig();
    }
    final expected = cfg.resolvedAssignedVehicle;
    final allowed = cfg.requiredSceneVehicles;
    final sceneVisible = game.config.developerDebugMode
        ? VehicleType.values.toSet()
        : allowed;
    final active = vehicleManager.activeVehicleType;
    final targetActive = allowed.contains(active) ? active : expected;
    final needsVehicleSwitch = active != targetActive;
    final currentVisible = vehicleManager.sceneVisibleVehicles;
    final visibilityChanged =
        currentVisible.length != sceneVisible.length ||
        !currentVisible.containsAll(sceneVisible);

    if (needsVehicleSwitch) {
      final targetComp = _getVehicleComponent(targetActive);
      final supportY = terrain.getTrackSupportHeightAt(targetComp.position.x);
      _setVehicleGroundHeight(targetComp, supportY);
      vehicleManager.selectVehicle(
        targetActive,
        visibleVehicles: sceneVisible,
      );
      _soilStateDirty = true;
      _worldStateDirty = true;
    } else if (visibilityChanged) {
      vehicleManager.setVisibleVehicles(sceneVisible);
    }

    _syncVehicleMountingFor(sceneVisible);
    for (final v in sceneVisible) {
      unawaited(ensureVehicleAssetsReady(v));
    }
  }

  void _setVehicleGroundHeight(PositionComponent comp, double supportY) {
    comp.position.y = supportY;
    if (comp is ExcavatorComponent) {
      comp.groundY = supportY;
    } else if (comp is DumpTruckComponent) {
      comp.groundY = supportY;
    } else if (comp is TelehandlerComponent) {
      comp.groundY = supportY;
    } else if (comp is HeavyHaulComponent) {
      comp.groundY = supportY;
    } else if (comp is MobileCraneComponent) {
      comp.groundY = supportY;
    }
  }

  PositionComponent _getVehicleComponent(VehicleType type) {
    switch (type) {
      case VehicleType.excavator:
        return excavator;
      case VehicleType.dumpTruck:
        return dumpTruck;
      case VehicleType.telehandler:
        return telehandler;
      case VehicleType.backhoeLoader:
        return backhoeLoader;
      case VehicleType.heavyHaul:
        return heavyHaul;
      case VehicleType.mobileCrane:
        return mobileCrane;
      case VehicleType.cementMixer:
        return cementMixer;
    }
  }

  /// Handles top-bar vehicle pill interaction safely without allowing Operator
  /// Mode to stray onto another mission's vehicle or hide companions.
  void handleTopBarVehicleAction({required bool developerDebugMode}) {
    if (!_initialized) return;
    if (developerDebugMode) {
      vehicleManager.toggleVehicle();
      _syncVehicleMountingFor(vehicleManager.sceneVisibleVehicles);
      unawaited(ensureVehicleAssetsReady(vehicleManager.activeVehicleType));
      return;
    }
    final cfg = _missionManager.config;
    final allowed = cfg.requiredSceneVehicles;
    if (allowed.length > 1) {
      final list = allowed.toList(growable: false);
      final currentIdx = list.indexOf(vehicleManager.activeVehicleType);
      final next = list[(currentIdx + 1) % list.length];
      final comp = _getVehicleComponent(next);
      final supportY = terrain.getTrackSupportHeightAt(comp.position.x);
      _setVehicleGroundHeight(comp, supportY);
      vehicleManager.selectVehicle(
        next,
        visibleVehicles: allowed,
      );
      _syncVehicleMountingFor(allowed);
      unawaited(ensureVehicleAssetsReady(next));
      _soilStateDirty = true;
      _worldStateDirty = true;
      return;
    }
    syncVehicleForActiveMission();
  }

  /// Ensures deferred high-resolution sprites for [type] are decoded into Flame's cache.
  Future<void> ensureVehicleAssetsReady(VehicleType type) async {
    if (!game.autoPreload) return;
    if (type == VehicleType.dumpTruck) {
      if (dumpTruck.activeSprites != null) return;
      await game.assetRepository.preloadAssets(
        game.images,
        includeAssetIds: GameAssetRepository.dumpTruckAssetIds,
      );
      final resolved = _resolveDumpTruckSprites();
      if (resolved != null) {
        dumpTruck.applyResolvedSprites(resolved);
      }
      return;
    }
    if (type == VehicleType.telehandler) {
      if (telehandler.activeSprites != null) return;
      await game.assetRepository.preloadAssets(
        game.images,
        includeAssetIds: GameAssetRepository.telehandlerAssetIds,
      );
      final resolved = _resolveTelehandlerSprites();
      if (resolved != null) {
        telehandler.applyResolvedSprites(resolved);
      }
      return;
    }
    if (type == VehicleType.backhoeLoader) {
      if (backhoeLoader.componentSprites != null) return;
      await game.assetRepository.preloadAssets(
        game.images,
        includeAssetIds: GameAssetRepository.backhoeAssetIds,
      );
      final resolved = _resolveBackhoeLoaderSprites();
      if (resolved != null) {
        backhoeLoader.applyResolvedSprites(resolved);
      }
      return;
    }
    if (type == VehicleType.heavyHaul) {
      if (heavyHaul.hasResolvedSprites) return;
      await game.assetRepository.preloadAssets(
        game.images,
        includeAssetIds: GameAssetRepository.heavyHaulAssetIds,
      );
      final resolved = _resolveHeavyHaulSprites();
      if (resolved != null) {
        heavyHaul.applyResolvedSprites(resolved);
      }
      return;
    }
    if (type == VehicleType.mobileCrane) {
      if (mobileCrane.activeSprites != null) return;
      await game.assetRepository.preloadAssets(
        game.images,
        includeAssetIds: MobileCraneComponent.useV611Runtime
            ? GameAssetRepository.mobileCraneV614AssetIds
            : GameAssetRepository.mobileCraneAssetIds,
      );
      final resolved = _resolveMobileCraneSprites();
      if (resolved != null) {
        mobileCrane.applyResolvedSprites(resolved);
      }
      return;
    }
    if (type == VehicleType.cementMixer) {
      if (cementMixer.activeSprites != null) return;
      await game.assetRepository.preloadAssets(
        game.images,
        includeAssetIds: GameAssetRepository.cementMixerV12AssetIds,
      );
      final resolved = _resolveCementMixerSprites();
      if (resolved != null) {
        cementMixer.applyResolvedSprites(resolved);
      }
    }
  }

  Map<String, Sprite>? _resolveCementMixerSprites() {
    if (!game.assetRepository.isLoaded(
      game.images,
      GameAssetRepository.idCmxChassisFrame,
    )) {
      return null;
    }
    final map = <String, Sprite>{};
    for (final id in GameAssetRepository.cementMixerV12AssetIds) {
      final img = game.assetRepository.getImage(game.images, id);
      if (img != null) {
        map[id] = Sprite(img);
      }
    }
    return map.containsKey('cmx_chassis_frame') &&
            map.containsKey('cmx_mixing_drum')
        ? map
        : null;
  }

  /// Synchronizes world mounting strictly to [requiredVehicles] while keeping
  /// every vehicle instance and its saved state intact in [VehicleManager].
  void _syncVehicleMountingFor(Set<VehicleType> requiredVehicles) {
    for (final vType in VehicleType.values) {
      final v = _getVehicleComponent(vType);
      if (requiredVehicles.contains(vType)) {
        if (!v.isMounted && v.parent == null) {
          add(v);
        }
      } else if (v.parent != null) {
        v.removeFromParent();
      }
    }
  }

  Map<String, Sprite>? _resolveDumpTruckSprites() {
    if (!game.assetRepository.isLoaded(game.images, GameAssetRepository.idDumpTruckChassis)) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }
    final ch = s(GameAssetRepository.idDumpTruckChassis);
    final cab = s(GameAssetRepository.idDumpTruckCab);
    final bed = s(GameAssetRepository.idDumpTruckBed);
    final fw = s(GameAssetRepository.idDumpTruckFrontWheel);
    final rw = s(GameAssetRepository.idDumpTruckRearWheel);
    final cyl = s(GameAssetRepository.idDumpTruckHydraulicCylinder);
    final tg = s(GameAssetRepository.idDumpTruckTailgate);
    final fMud = s(GameAssetRepository.idDumpTruckFrontMudguard);
    final rMud = s(GameAssetRepository.idDumpTruckRearMudguard);
    final fuel = s(GameAssetRepository.idDumpTruckFuelTank);
    final exh = s(GameAssetRepository.idDumpTruckExhaustStack);
    final carrier = s(GameAssetRepository.idDumpTruckSpareTireCarrier);
    final toolbox = s(GameAssetRepository.idDumpTruckUtilityToolbox);

    if (ch == null || cab == null || bed == null || fw == null || rw == null) {
      return null;
    }
    final map = <String, Sprite>{
      'dumptruck_chassis': ch,
      'dumptruck_cab': cab,
      'dumptruck_bed': bed,
      'dumptruck_front_wheel': fw,
      'dumptruck_rear_wheel': rw,
    };
    if (cyl != null) map['dumptruck_hydraulic_cylinder'] = cyl;
    if (tg != null) map['dumptruck_tailgate'] = tg;
    if (fMud != null) map['dumptruck_front_mudguard'] = fMud;
    if (rMud != null) map['dumptruck_rear_mudguard'] = rMud;
    if (fuel != null) map['dumptruck_fuel_tank'] = fuel;
    if (exh != null) map['dumptruck_exhaust_stack'] = exh;
    if (carrier != null) map['dumptruck_spare_tire_carrier'] = carrier;
    if (toolbox != null) map['dumptruck_utility_toolbox'] = toolbox;
    return map;
  }

  Map<String, Sprite>? _resolveTelehandlerSprites() {
    if (!game.assetRepository.isLoaded(
      game.images,
      GameAssetRepository.idTelehandlerChassis,
    )) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }

    final chassis = s(GameAssetRepository.idTelehandlerChassis);
    final counterweight = s(GameAssetRepository.idTelehandlerCounterweight);
    final cab = s(GameAssetRepository.idTelehandlerCab);
    final fw = s(GameAssetRepository.idTelehandlerFrontWheel);
    final rw = s(GameAssetRepository.idTelehandlerRearWheel);
    final fMud = s(GameAssetRepository.idTelehandlerFrontMudguard);
    final rMud = s(GameAssetRepository.idTelehandlerRearMudguard);
    final bb = s(GameAssetRepository.idTelehandlerBoomBase);
    final bi = s(GameAssetRepository.idTelehandlerBoomInner);
    final bh = s(GameAssetRepository.idTelehandlerBoomHeadCoupler);
    final cyl = s(GameAssetRepository.idTelehandlerBoomHydraulicCylinder);
    final pis = s(GameAssetRepository.idTelehandlerBoomHydraulicPiston);
    final fk = s(GameAssetRepository.idTelehandlerForkCarriage);
    final fp = s(GameAssetRepository.idTelehandlerForkPair);
    final out = s(GameAssetRepository.idTelehandlerOutrigger);
    final hl = s(GameAssetRepository.idTelehandlerHeadlights);
    final rl = s(GameAssetRepository.idTelehandlerRearLights);
    final beacon = s(GameAssetRepository.idTelehandlerRoofBeacon);
    final exhaust = s(GameAssetRepository.idTelehandlerExhaustPipe);

    if (chassis == null ||
        cab == null ||
        bb == null ||
        bi == null ||
        bh == null ||
        fk == null ||
        fp == null ||
        fw == null) {
      return null;
    }
    final map = <String, Sprite>{
      GameAssetRepository.idTelehandlerChassis: chassis,
      GameAssetRepository.idTelehandlerCab: cab,
      GameAssetRepository.idTelehandlerBoomBase: bb,
      GameAssetRepository.idTelehandlerBoomInner: bi,
      GameAssetRepository.idTelehandlerBoomHeadCoupler: bh,
      GameAssetRepository.idTelehandlerForkCarriage: fk,
      GameAssetRepository.idTelehandlerForkPair: fp,
      GameAssetRepository.idTelehandlerFrontWheel: fw,
    };
    if (rw != null) map[GameAssetRepository.idTelehandlerRearWheel] = rw;
    if (counterweight != null) {
      map[GameAssetRepository.idTelehandlerCounterweight] = counterweight;
    }
    if (fMud != null) {
      map[GameAssetRepository.idTelehandlerFrontMudguard] = fMud;
    }
    if (rMud != null) {
      map[GameAssetRepository.idTelehandlerRearMudguard] = rMud;
    }
    if (cyl != null) {
      map[GameAssetRepository.idTelehandlerBoomHydraulicCylinder] = cyl;
    }
    if (pis != null) {
      map[GameAssetRepository.idTelehandlerBoomHydraulicPiston] = pis;
    }
    if (out != null) map[GameAssetRepository.idTelehandlerOutrigger] = out;
    if (hl != null) map[GameAssetRepository.idTelehandlerHeadlights] = hl;
    if (rl != null) map[GameAssetRepository.idTelehandlerRearLights] = rl;
    if (beacon != null) map[GameAssetRepository.idTelehandlerRoofBeacon] = beacon;
    if (exhaust != null) {
      map[GameAssetRepository.idTelehandlerExhaustPipe] = exhaust;
    }
    return map;
  }

  Map<String, Sprite>? _resolveBackhoeLoaderSprites() {
    if (!game.assetRepository.isLoaded(game.images, GameAssetRepository.idBackhoeChassis)) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }

    final map = <String, Sprite>{};

    void put(String key, String assetId) {
      final sprite = s(assetId);
      if (sprite != null) {
        map[key] = sprite;
        map[assetId] = sprite;
      }
    }

    put('backhoe_chassis', GameAssetRepository.idBackhoeChassis);
    put('backhoe_counterweight', GameAssetRepository.idBackhoeCounterweight);
    put('backhoe_cab', GameAssetRepository.idBackhoeCab);
    put('backhoe_front_mudguard', GameAssetRepository.idBackhoeFrontMudguard);
    put('backhoe_rear_mudguard', GameAssetRepository.idBackhoeRearMudguard);
    put('backhoe_front_arm', GameAssetRepository.idBackhoeFrontArm);
    put('backhoe_front_bucket', GameAssetRepository.idBackhoeFrontBucket);
    put('backhoe_rear_boom', GameAssetRepository.idBackhoeRearBoom);
    put('backhoe_rear_dipper', GameAssetRepository.idBackhoeRearDipper);
    put('backhoe_rear_bucket', GameAssetRepository.idBackhoeRearBucket);
    put('backhoe_stabilizer_leg', GameAssetRepository.idBackhoeStabilizerLeg);
    put('backhoe_headlights', GameAssetRepository.idBackhoeHeadlights);
    put('backhoe_rear_lights', GameAssetRepository.idBackhoeRearLights);
    put('backhoe_roof_beacon', GameAssetRepository.idBackhoeRoofBeacon);
    put('backhoe_exhaust_pipe', GameAssetRepository.idBackhoeExhaustPipe);
    put('backhoe_front_lift_cylinder', GameAssetRepository.idBackhoeFrontLiftCylinder);
    put('backhoe_front_lift_piston', GameAssetRepository.idBackhoeFrontLiftPiston);
    put('backhoe_front_bucket_cylinder', GameAssetRepository.idBackhoeFrontBucketCylinder);
    put('backhoe_front_bucket_piston', GameAssetRepository.idBackhoeFrontBucketPiston);
    put('backhoe_rear_boom_cylinder', GameAssetRepository.idBackhoeRearBoomCylinder);
    put('backhoe_rear_boom_piston', GameAssetRepository.idBackhoeRearBoomPiston);
    put('backhoe_rear_dipper_cylinder', GameAssetRepository.idBackhoeRearDipperCylinder);
    put('backhoe_rear_dipper_piston', GameAssetRepository.idBackhoeRearDipperPiston);
    put('backhoe_rear_bucket_cylinder', GameAssetRepository.idBackhoeRearBucketCylinder);
    put('backhoe_rear_bucket_piston', GameAssetRepository.idBackhoeRearBucketPiston);
    put('backhoe_stabilizer_cylinder', GameAssetRepository.idBackhoeStabilizerCylinder);
    put('backhoe_stabilizer_piston', GameAssetRepository.idBackhoeStabilizerPiston);
    put('backhoe_front_wheel', GameAssetRepository.idBackhoeFrontWheel);
    put('backhoe_rear_wheel', GameAssetRepository.idBackhoeRearWheel);
    put('backhoe_stabilizer', GameAssetRepository.idBackhoeStabilizer);

    if (!map.containsKey('backhoe_chassis')) return null;
    return map;
  }

  Map<String, Sprite>? _resolveHeavyHaulSprites() {
    if (!game.assetRepository.isLoaded(game.images, GameAssetRepository.idHeavyHaulChassis)) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }

    final map = <String, Sprite>{};

    void put(String key, String assetId) {
      final sprite = s(assetId);
      if (sprite != null) {
        map[key] = sprite;
        map[assetId] = sprite;
      }
    }

    put('heavyhaul_chassis', GameAssetRepository.idHeavyHaulChassis);
    put('heavyhaul_cab', GameAssetRepository.idHeavyHaulCab);
    put('heavyhaul_wheel', GameAssetRepository.idHeavyHaulWheel);
    put('lowboy_deck', GameAssetRepository.idLowboyDeck);
    put('lowboy_gooseneck', GameAssetRepository.idLowboyGooseneck);
    put('lowboy_ramp', GameAssetRepository.idLowboyRamp);
    put('lowboy_wheel', GameAssetRepository.idLowboyWheel);

    put('chassis', GameAssetRepository.idHeavyHaulChassis);
    put('cab', GameAssetRepository.idHeavyHaulCab);
    put('front_wheel', GameAssetRepository.idHeavyHaulWheel);
    put('rear_wheel_01', GameAssetRepository.idHeavyHaulWheel);
    put('rear_wheel_02', GameAssetRepository.idHeavyHaulWheel);
    put('deck', GameAssetRepository.idLowboyDeck);
    put('gooseneck', GameAssetRepository.idLowboyGooseneck);
    put('ramp_left', GameAssetRepository.idLowboyRamp);

    put('counterweight', 'heavy_haul_counterweight');
    put('front_mudguard', 'heavy_haul_front_mudguard');
    put('rear_mudguard', 'heavy_haul_rear_mudguard');
    put('fuel_tank', 'heavy_haul_fuel_tank');
    put('exhaust_stack', 'heavy_haul_exhaust_stack');
    put('headlights', 'heavy_haul_headlights');
    put('rear_lights', 'heavy_haul_rear_lights');
    put('side_mirror', 'heavy_haul_side_mirror');
    put('fifth_wheel', 'heavy_haul_fifth_wheel');
    put('air_tanks', 'heavy_haul_air_tanks');

    put('main_frame', 'lowboy_trailer_main_frame');
    put('landing_leg', 'lowboy_trailer_landing_leg');
    put('axle_bogie', 'lowboy_trailer_axle_bogie');
    put('mudguard', 'lowboy_trailer_mudguard');
    put('ramp_right', 'lowboy_trailer_ramp_right');
    put('ramp_cylinder', 'lowboy_trailer_ramp_cylinder');
    put('ramp_piston', 'lowboy_trailer_ramp_piston');
    put('tail_lights', 'lowboy_trailer_tail_lights');

    put('cargo_steel_beams', 'cargo_steel_beams');
    put('cargo_concrete_pipe', 'cargo_concrete_pipe');
    put('cargo_excavator_compact', 'cargo_excavator_compact');

    if (!map.containsKey('heavyhaul_chassis')) return null;
    return map;
  }

  Map<String, Sprite>? _resolveMobileCraneSprites() {
    if (MobileCraneComponent.useV611Runtime) {
      return _resolveMobileCraneV611Sprites();
    }
    return _resolveMobileCraneV5Sprites();
  }

  Map<String, Sprite>? _resolveMobileCraneV611Sprites() {
    if (!game.assetRepository.isLoaded(
      game.images,
      GameAssetRepository.idCraneV614CarrierChassis,
    )) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }

    final map = <String, Sprite>{};
    void put(String key, String assetId) {
      final sp = s(assetId);
      if (sp != null) map[key] = sp;
    }

    put('v6_1_1_wheel_axle_1', GameAssetRepository.idCraneV614WheelAxle1);
    put('v6_1_1_wheel_axle_2', GameAssetRepository.idCraneV614WheelAxle2);
    put('v6_1_1_wheel_axle_3', GameAssetRepository.idCraneV614WheelAxle3);
    put('v6_1_1_wheel_axle_4', GameAssetRepository.idCraneV614WheelAxle4);
    put('v6_1_1_wheel_axle_5', GameAssetRepository.idCraneV614WheelAxle5);
    put('v6_1_1_driver_cabin', GameAssetRepository.idCraneV614DriverCabin);
    put('v6_1_1_carrier_exhaust', GameAssetRepository.idCraneV614CarrierExhaust);
    put('v6_1_1_carrier_engine_hood', GameAssetRepository.idCraneV614CarrierEngineHood);
    put('v6_1_1_carrier_fuel_tank', GameAssetRepository.idCraneV614CarrierFuelTank);
    put('v6_1_1_carrier_ladder', GameAssetRepository.idCraneV614CarrierLadder);
    put('v6_1_1_carrier_storage_panels', GameAssetRepository.idCraneV614CarrierStoragePanels);
    put('v6_1_1_carrier_mudguards', GameAssetRepository.idCraneV614CarrierMudguards);
    put('v6_1_1_slewing_platform', GameAssetRepository.idCraneV614SlewingPlatform);
    put('v6_1_1_counterweight', GameAssetRepository.idCraneV614Counterweight);
    put('v6_1_1_rotating_superstructure', GameAssetRepository.idCraneV614RotatingSuperstructure);
    put('v6_1_1_rear_rope_guide_pulley', GameAssetRepository.idCraneV614RearRopeGuidePulley);
    put('v6_1_1_rear_rope_guide_bracket', GameAssetRepository.idCraneV614RearRopeGuideBracket);
    put('v6_1_1_handrail', GameAssetRepository.idCraneV614Handrail);
    put('v6_1_1_winch_drum', GameAssetRepository.idCraneV614WinchDrum);
    put('v6_1_1_winch_platform', GameAssetRepository.idCraneV614WinchPlatform);
    put('v6_1_1_boom_section_1', GameAssetRepository.idCraneV614BoomSection1);
    put('v6_1_1_boom_section_2', GameAssetRepository.idCraneV614BoomSection2);
    put('v6_1_1_boom_section_3', GameAssetRepository.idCraneV614BoomSection3);
    put('v6_1_1_boom_tip_pulley', GameAssetRepository.idCraneV614BoomTipPulley);
    put('v6_1_1_boom_lower_pulley', GameAssetRepository.idCraneV614BoomLowerPulley);
    put('v6_1_1_boom_head', GameAssetRepository.idCraneV614BoomHead);
    put('v6_1_1_hydraulic_clevis_pin', GameAssetRepository.idCraneV614HydraulicClevisPin);
    put('v6_1_1_cable_attachment', GameAssetRepository.idCraneV614CableAttachment);
    put('v6_1_1_hook_block', GameAssetRepository.idCraneV614HookBlock);
    put('v6_1_1_lifting_hook', GameAssetRepository.idCraneV614LiftingHook);
    put('v6_1_1_mid_outrigger_housing', GameAssetRepository.idCraneV614MidOutriggerHousing);
    put('v6_1_1_mid_outrigger_footpad', GameAssetRepository.idCraneV614MidOutriggerFootpad);
    put('v6_1_1_outrigger_leg', GameAssetRepository.idCraneV614OutriggerLeg);
    put('v6_1_1_outrigger_footpad', GameAssetRepository.idCraneV614OutriggerFootpad);
    put('v6_1_1_upper_cab_glass', GameAssetRepository.idCraneV614UpperCabGlass);
    put('v6_1_1_luffing_cylinder_barrel', GameAssetRepository.idCraneV614LuffingCylinderBarrel);
    put('v6_1_1_luffing_piston_rod', GameAssetRepository.idCraneV614LuffingPistonRod);
    put('v6_1_1_carrier_chassis', GameAssetRepository.idCraneV614CarrierChassis);
    put('v6_1_1_outrigger_housing', GameAssetRepository.idCraneV614OutriggerHousing);
    put('v6_1_1_rear_outrigger_piston', GameAssetRepository.idCraneV614RearOutriggerPiston);
    put('v6_1_1_mid_outrigger_piston', GameAssetRepository.idCraneV614MidOutriggerPiston);
    put('v6_1_1_upper_cab_frame', GameAssetRepository.idCraneV614UpperCabFrame);
    put('v6_1_1_upper_operator_cabin', GameAssetRepository.idCraneV614UpperOperatorCabin);
    put('v6_1_1_boom_base', GameAssetRepository.idCraneV614BoomBase);
    put('v6_1_1_outrigger_beam', GameAssetRepository.idCraneV614OutriggerBeam);

    if (!map.containsKey('v6_1_1_carrier_chassis') ||
        !map.containsKey('v6_1_1_boom_base') ||
        !map.containsKey('v6_1_1_outrigger_leg') ||
        !map.containsKey('v6_1_1_outrigger_footpad')) {
      return null;
    }
    return map;
  }

  Map<String, Sprite>? _resolveMobileCraneV5Sprites() {
    if (!game.assetRepository.isLoaded(
      game.images,
      GameAssetRepository.idCraneV5CarrierChassis,
    )) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }

    final map = <String, Sprite>{};
    void put(String key, String assetId) {
      final sp = s(assetId);
      if (sp != null) map[key] = sp;
    }

    put('v5_carrier_chassis', GameAssetRepository.idCraneV5CarrierChassis);
    put('v5_driver_cabin', GameAssetRepository.idCraneV5DriverCabin);
    put('v5_carrier_engine_hood', GameAssetRepository.idCraneV5CarrierEngineHood);
    put('v5_carrier_exhaust', GameAssetRepository.idCraneV5CarrierExhaust);
    put('v5_carrier_fuel_tank', GameAssetRepository.idCraneV5CarrierFuelTank);
    put('v5_carrier_ladder', GameAssetRepository.idCraneV5CarrierLadder);
    put('v5_carrier_mudguards', GameAssetRepository.idCraneV5CarrierMudguards);
    put('v5_carrier_storage_panels', GameAssetRepository.idCraneV5CarrierStoragePanels);
    put('v5_wheel_axle_1', GameAssetRepository.idCraneV5WheelAxle1);
    put('v5_wheel_axle_2', GameAssetRepository.idCraneV5WheelAxle2);
    put('v5_wheel_axle_3', GameAssetRepository.idCraneV5WheelAxle3);
    put('v5_wheel_axle_4', GameAssetRepository.idCraneV5WheelAxle4);
    put('v5_wheel_axle_5', GameAssetRepository.idCraneV5WheelAxle5);
    put('v5_slewing_platform', GameAssetRepository.idCraneV5SlewingPlatform);
    put('v5_rotating_superstructure', GameAssetRepository.idCraneV5RotatingSuperstructure);
    put('v5_upper_operator_cabin', GameAssetRepository.idCraneV5UpperOperatorCabin);
    put('v5_counterweight', GameAssetRepository.idCraneV5Counterweight);
    put('v5_counterweight_tray', GameAssetRepository.idCraneV5CounterweightTray);
    put('v5_superstructure_handrail', GameAssetRepository.idCraneV5SuperstructureHandrail);
    put('v5_winch_platform', GameAssetRepository.idCraneV5WinchPlatform);
    put('v5_winch_drum', GameAssetRepository.idCraneV5WinchDrum);
    put('v5_boom_base', GameAssetRepository.idCraneV5BoomBase);
    put('v5_boom_section_1', GameAssetRepository.idCraneV5BoomSection1);
    put('v5_boom_section_2', GameAssetRepository.idCraneV5BoomSection2);
    put('v5_boom_section_3', GameAssetRepository.idCraneV5BoomSection3);
    put('v5_boom_head', GameAssetRepository.idCraneV5BoomHead);
    put('v5_boom_top_pulley', GameAssetRepository.idCraneV5BoomTopPulley);
    put('v5_boom_bottom_pulley', GameAssetRepository.idCraneV5BoomBottomPulley);
    put('v5_luffing_cylinder_barrel', GameAssetRepository.idCraneV5LuffingCylinderBarrel);
    put('v5_luffing_piston_rod', GameAssetRepository.idCraneV5LuffingPistonRod);
    put('v5_hydraulic_clevis_pin', GameAssetRepository.idCraneV5HydraulicClevisPin);
    put('v5_cable_attachment', GameAssetRepository.idCraneV5CableAttachment);
    put('v5_hook_block', GameAssetRepository.idCraneV5HookBlock);
    put('v5_lifting_hook', GameAssetRepository.idCraneV5LiftingHook);
    put('v5_outrigger_housing', GameAssetRepository.idCraneV5OutriggerHousing);
    put('v5_outrigger_beam', GameAssetRepository.idCraneV5OutriggerBeam);
    put('v5_outrigger_leg', GameAssetRepository.idCraneV5OutriggerLeg);
    put('v5_outrigger_footpad', GameAssetRepository.idCraneV5OutriggerFootpad);

    if (!map.containsKey('v5_carrier_chassis') ||
        !map.containsKey('v5_boom_base') ||
        !map.containsKey('v5_outrigger_leg') ||
        !map.containsKey('v5_outrigger_footpad')) {
      return null;
    }
    return map;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isReady || _worldResetInProgress) return;

    final safeDt = dt.clamp(0.0, 0.1);
    if (safeDt <= 0.0) return;

    final activeX = vehicleManager.activeVehicleWorldX;
    final targetCamX = game.config.cameraFollowEnabled
        ? activeX.clamp(
            GameConstants.cameraMinX,
            GameConstants.cameraMaxX,
          )
        : 0.0;
    final currentCam = game.camera.viewfinder.position;
    final currentCamX = currentCam.x;
    double resolvedCamX = currentCamX;
    if ((targetCamX - currentCamX).abs() > 0.05) {
      final alpha =
          1.0 - math.exp(-GameConstants.cameraFollowSmoothness * safeDt);
      resolvedCamX = currentCamX + (targetCamX - currentCamX) * alpha;
      game.camera.viewfinder.position = Vector2(resolvedCamX, currentCam.y);
    } else if (currentCamX != targetCamX) {
      resolvedCamX = targetCamX;
      game.camera.viewfinder.position = Vector2(targetCamX, currentCam.y);
    }

    // Update continuous horizon and camera-aware terrain segments across full viewport width.
    final viewW = game.currentLogicalViewportWidth;
    backdrop.updateCameraSpan(resolvedCamX, viewW);
    terrain.updateTerrainForViewport(
      cameraCenterX: resolvedCamX,
      viewportWidth: viewW,
      excavatorX: activeX,
    );
    soilDeposits.updateCameraSpan(resolvedCamX, viewW);
    _syncDecorationSpans(resolvedCamX, viewW);
    lastRemovedVolumePerUpdate = 0.0;
    lastDepositedVolumePerUpdate = 0.0;

    // Apply bucket terrain digging only when DIG is held AND remaining bucket capacity > 0.
    // Soil removal is constrained to remainingCapacity BEFORE deformation so zero soil is lost.
    final curBucketTip = excavator.computeBucketTipWorld();
    final curBucketAngleDeg = excavator.rigPose.bucketAngleDeg;
    final curlDeltaDeg = _prevBucketAngleDeg != null
        ? (curBucketAngleDeg - _prevBucketAngleDeg!)
        : 0.0;

    bool dugThisStep = false;
    if (vehicleManager.isExcavatorActive &&
        game.operatorInput.dig &&
        !excavator.bucketSoil.isFull) {
      final remainingCap = excavator.bucketSoil.remainingCapacity;
      final digResult = terrain.digWithBucket(
        bucketTipWorld: curBucketTip,
        bucketCollisionBoundsWorld: excavator
            .computeBucketCollisionBoundsWorld(),
        dt: safeDt,
        maxVolumeToRemove: remainingCap,
        previousBucketTipWorld: _prevBucketTipWorld,
        curlDeltaDeg: curlDeltaDeg,
        isScoopOriented: !excavator.isBucketOrientedForDumping,
      );
      if (digResult.validDig && digResult.removedVolume > 0.0) {
        dugThisStep = true;
        lastRemovedVolumePerUpdate = digResult.removedVolume;
        final collected = excavator.bucketSoil.collect(digResult.removedVolume);
        _totalCollectedDuringSession += collected;
        if (collected > 0.0) {
          _soilStateDirty = true;
        }
        _missionManager.recordDig(
          digResult,
          collectedVolume: collected,
          bucketCurrentVolumeAfterCollect: excavator.bucketSoil.currentVolume,
        );
      }
    }

    _prevBucketTipWorld = curBucketTip;
    _prevBucketAngleDeg = curBucketAngleDeg;

    // Dump carried soil only when DUMP is actively held, bucket is oriented downward,
    // and discharge mouth is above solid terrain.
    if (vehicleManager.isExcavatorActive &&
        game.operatorInput.dump &&
        !dugThisStep) {
      lastDepositedVolumePerUpdate = _tryDumpBucketSoil(safeDt);
      _totalDumpedDuringSession += lastDepositedVolumePerUpdate;
      if (lastDepositedVolumePerUpdate > 0.0) {
        _soilStateDirty = true;
        final dischargeWorld = excavator.computeBucketDischargeWorld();
        final groundAtPour = terrain.getGroundHeightAt(dischargeWorld.x);
        soilParticles.emitForTransfer(
          mouthWorld: dischargeWorld,
          transferredVolume: lastDepositedVolumePerUpdate,
          groundY: groundAtPour,
          initialVx: excavator.currentVelocityX,
        );
      }
    }
    excavator.setActiveDumping(
      vehicleManager.isExcavatorActive && lastDepositedVolumePerUpdate > 0.0,
    );

    // Sync live mission HUD observations (current depth inside zone & carried soil).
    final tipDepthInTerrain = _deformationStore.getDepthDeltaAtWorldX(
      curBucketTip.x,
    );
    _missionManager.updateLiveObservations(
      bucketSoilVolume: excavator.bucketSoil.currentVolume,
      bucketTipWorldX: curBucketTip.x,
      terrainDepthAtTipPx: tipDepthInTerrain,
    );

    // Keep all visible scene vehicles grounded smoothly along terrain elevation.
    for (final vType in vehicleManager.sceneVisibleVehicles) {
      final comp = _getVehicleComponent(vType);
      final supportY = terrain.getTrackSupportHeightAt(comp.position.x);
      _setVehicleGroundHeight(comp, supportY);
      if (vType == VehicleType.excavator) {
        final rearSupportY = terrain.getTrackSupportHeightAt(
          excavator.position.x - 48.0,
        );
        final frontSupportY = terrain.getTrackSupportHeightAt(
          excavator.position.x + 48.0,
        );
        excavator.setTerrainGradeAngle(
          math.atan2(frontSupportY - rearSupportY, 96.0),
        );
      } else {
        final halfBase = switch (vType) {
          VehicleType.dumpTruck => 65.0,
          VehicleType.telehandler => 55.0,
          VehicleType.heavyHaul => 90.0,
          VehicleType.mobileCrane => 80.0,
          _ => 50.0,
        };
        final rearY = terrain.getTrackSupportHeightAt(comp.position.x - halfBase);
        final frontY = terrain.getTrackSupportHeightAt(comp.position.x + halfBase);
        final grade = math.atan2(frontY - rearY, halfBase * 2.0);
        if (comp is DumpTruckComponent) {
          comp.setTerrainGradeAngle(grade);
        } else if (comp is TelehandlerComponent) {
          comp.setTerrainGradeAngle(grade);
        } else if (comp is HeavyHaulComponent) {
          comp.setTerrainGradeAngle(grade);
        } else if (comp is MobileCraneComponent) {
          comp.setTerrainGradeAngle(grade);
        }
      }
    }

    // Process vehicle-specific objective progress updates for Levels 4-8
    switch (vehicleManager.activeVehicleType) {
      case VehicleType.excavator:
        break;
      case VehicleType.dumpTruck:
        if (dumpTruck.isUnloadingCargo) {
          unloadDumpTruckCargo(safeDt);
        }
        final posLoadObj = _objBySuffix('_1_position_loading');
        final receiveObj = _objBySuffix('_2_receive_cargo');
        final transportObj = _objBySuffix('_3_transport_cargo');
        final inLoadZone = _missionManager.config.missionNumber == 4
            ? (dumpTruck.position.x >= 1000.0 && dumpTruck.position.x <= 1600.0)
            : (posLoadObj != null && posLoadObj.containsPrimaryX(dumpTruck.position.x));
        final inDumpZone = _missionManager.config.missionNumber == 4
            ? (dumpTruck.position.x >= 3600.0 && dumpTruck.position.x <= 4200.0)
            : (transportObj != null && transportObj.containsSecondaryX(dumpTruck.position.x));
        if (posLoadObj != null && inLoadZone) {
          _missionManager.recordPickup(
            objectId: posLoadObj.id,
            objectType: 'zone',
            worldX: dumpTruck.position.x,
            targetObjectiveId: posLoadObj.id,
          );
        } else if (transportObj != null && inDumpZone) {
          final hasReceivedRequiredCargo = receiveObj != null &&
              _missionManager.mission.objectiveTracker
                  .isObjectiveCompleted(receiveObj.id) &&
              dumpTruck.cargoVolume > 0.0;
          if (hasReceivedRequiredCargo) {
            _missionManager.recordDelivery(
              objectId: transportObj.id,
              objectType: 'soil',
              worldX: dumpTruck.position.x,
              targetObjectiveId: transportObj.id,
            );
          }
        }
      case VehicleType.telehandler:
        final th = telehandler;
        final tracker = _missionManager.mission.objectiveTracker;
        final famObj = _objBySuffix('_1_familiarization');
        final boomObj = _objBySuffix('_2_boom_ops');
        final alignObj = _objBySuffix('_3_fork_align');
        final pickupObj = _objBySuffix('_4_pickup_ground');
        final routeObj = _objBySuffix('_5_transport_route');
        final rebarObj = _objBySuffix('_7_precision_rebar');
        final parkObj = _objBySuffix('_8_challenge_park');
        final inStagingLane = _missionManager.config.missionNumber == 5
            ? (th.position.x >= 500.0 && th.position.x <= 800.0)
            : (famObj != null && famObj.containsPrimaryX(th.position.x));
        if (famObj != null && inStagingLane) {
          if (th.hasDrivenForward && th.hasDrivenReverse) {
            _missionManager.recordPickup(
              objectId: famObj.id,
              objectType: 'drive',
              worldX: th.position.x,
              targetObjectiveId: famObj.id,
            );
          }
          if (boomObj != null &&
              tracker.isObjectiveCompleted(famObj.id) &&
              th.hasPitchedBoom &&
              th.hasExtendedBoom) {
            _missionManager.recordPickup(
              objectId: boomObj.id,
              objectType: 'boom',
              worldX: th.position.x,
              targetObjectiveId: boomObj.id,
            );
          }
        }
        if (boomObj != null &&
            alignObj != null &&
            tracker.isObjectiveCompleted(boomObj.id) &&
            !tracker.isObjectiveCompleted(alignObj.id) &&
            !th.isCarryingPayload) {
          final brick = physicsManager.getObject('brick_pallet_01');
          final forkTip = th.computeForkTipWorld();
          if (brick != null &&
              (forkTip.x - brick.worldX).abs() <= 140.0 &&
              th.boomPitchRad <= 0.30 &&
              th.forkTiltRad.abs() <= 0.25) {
            _missionManager.recordPrecisionPlace(
              objectId: brick.id,
              objectType: brick.type,
              worldX: forkTip.x,
              targetObjectiveId: alignObj.id,
            );
          }
        }
        final inRouteZone = _missionManager.config.missionNumber == 5
            ? (th.position.x >= 1400.0 && th.position.x <= 1800.0)
            : (routeObj != null && routeObj.containsSecondaryX(th.position.x));
        if (pickupObj != null &&
            routeObj != null &&
            tracker.isObjectiveCompleted(pickupObj.id) &&
            th.isCarryingPayload &&
            th.carriedPayload!.id == 'brick_pallet_01' &&
            inRouteZone) {
          _missionManager.recordDelivery(
            objectId: routeObj.id,
            objectType: 'brickPallet',
            worldX: th.position.x,
            targetObjectiveId: routeObj.id,
          );
        }
        final inParkZone = _missionManager.config.missionNumber == 5
            ? (th.position.x >= 3400.0 && th.position.x <= 3800.0)
            : (parkObj != null && parkObj.containsPrimaryX(th.position.x));
        if (rebarObj != null &&
            parkObj != null &&
            tracker.isObjectiveCompleted(rebarObj.id) &&
            !th.isCarryingPayload &&
            inParkZone &&
            th.boomExtensionRatio <= 0.15 &&
            th.boomPitchRad <= 0.15 &&
            th.isOutriggerDeployed) {
          _missionManager.recordDelivery(
            objectId: parkObj.id,
            objectType: 'park',
            worldX: th.position.x,
            targetObjectiveId: parkObj.id,
          );
        }
      case VehicleType.backhoeLoader:
        final bh = backhoeLoader;
        if (bh.isStabilizerDeployed) {
          _missionManager.recordDebrisClear(
            objectId: 'm6_obj_1_stabilizers',
            objectType: 'stabilizer',
            worldX: bh.position.x,
            targetObjectiveId: 'm6_obj_1_stabilizers',
          );
        }
        if ((bh.input.rearBucketCurl ||
                bh.input.rearBoomUp ||
                bh.input.rearBoomDown) &&
            bh.isStabilizerDeployed &&
            !bh.isRearBucketFull) {
          final rearTip = bh.computeRearBucketTipWorld();
          final rearBounds = bh.computeRearBucketCollisionBoundsWorld();
          final digResult = terrain.digWithBucket(
            bucketTipWorld: rearTip,
            bucketCollisionBoundsWorld: rearBounds,
            dt: safeDt,
            maxVolumeToRemove: bh.rearRemainingCapacity,
          );
          if (digResult.validDig && digResult.removedVolume > 0.0) {
            final collected = bh.loadRearSoil(digResult.removedVolume);
            _totalCollectedDuringSession += collected;
            lastRemovedVolumePerUpdate = digResult.removedVolume;
            _soilStateDirty = true;
            _missionManager.recordDig(
              digResult,
              collectedVolume: collected,
            );
          }
        }
        if (bh.input.rearBucketDump &&
            bh.rearSoilVolume > 0.0 &&
            bh.rearBucketAngleRad >= 0.20) {
          final discharged = bh.unloadRearSoil(2500.0 * safeDt);
          if (discharged > 0.0) {
            final pourWorld = bh.computeRearBucketTipWorld();
            final groundAtPour = terrain.getGroundHeightAt(pourWorld.x);
            final deposit = _soilDepositStore.addDeposit(
              worldX: pourWorld.x,
              baseGroundY: groundAtPour,
              groundRelativeOffset:
                  groundAtPour - terrain.generator.evaluateSurfaceY(pourWorld.x),
              volume: discharged,
              category: SoilCategory.mixed,
            );
            if (deposit != null) {
              _totalDumpedDuringSession += discharged;
              lastDepositedVolumePerUpdate = discharged;
              _soilStateDirty = true;
              soilParticles.emitForTransfer(
                mouthWorld: pourWorld,
                transferredVolume: discharged,
                groundY: groundAtPour,
                initialVx: bh.linearVelocity,
              );
            }
          }
        }
        if ((bh.input.frontBucketCurl || bh.input.frontArmDown) &&
            !bh.isStabilizerDeployed &&
            !bh.isFrontBucketFull) {
          final frontTip = bh.computeFrontBucketTipWorld();
          final frontBounds = bh.computeFrontBucketCollisionBoundsWorld();
          final digResult = terrain.digWithBucket(
            bucketTipWorld: frontTip,
            bucketCollisionBoundsWorld: frontBounds,
            dt: safeDt,
            maxVolumeToRemove: bh.frontRemainingCapacity,
          );
          if (digResult.validDig && digResult.removedVolume > 0.0) {
            final collected = bh.loadFrontSoil(digResult.removedVolume);
            _totalCollectedDuringSession += collected;
            lastRemovedVolumePerUpdate = digResult.removedVolume;
            _soilStateDirty = true;
            if (bh.frontSoilVolume > 0.0) {
              _missionManager.recordPickup(
                objectId: 'm6_front_soil',
                objectType: 'soil',
                worldX: bh.position.x,
                targetObjectiveId: 'm6_obj_3_front_scoop',
              );
            }
          }
        }
        if (bh.input.frontBucketDump &&
            bh.frontSoilVolume > 0.0 &&
            bh.frontBucketAngleRad >= 0.20) {
          final discharged = bh.unloadFrontSoil(2500.0 * safeDt);
          if (discharged > 0.0) {
            final pourWorld = bh.computeFrontBucketTipWorld();
            final groundAtPour = terrain.getGroundHeightAt(pourWorld.x);
            final deposit = _soilDepositStore.addDeposit(
              worldX: pourWorld.x,
              baseGroundY: groundAtPour,
              groundRelativeOffset:
                  groundAtPour - terrain.generator.evaluateSurfaceY(pourWorld.x),
              volume: discharged,
              category: SoilCategory.mixed,
            );
            if (deposit != null) {
              _totalDumpedDuringSession += discharged;
              lastDepositedVolumePerUpdate = discharged;
              _soilStateDirty = true;
              soilParticles.emitForTransfer(
                mouthWorld: pourWorld,
                transferredVolume: discharged,
                groundY: groundAtPour,
                initialVx: bh.linearVelocity,
              );
              if (bh.position.x >= 3200.0 && bh.position.x <= 3600.0) {
                _missionManager.recordDelivery(
                  objectId: 'm6_front_dump',
                  objectType: 'soil',
                  worldX: bh.position.x,
                  targetObjectiveId: 'm6_obj_4_dump_disposal',
                );
              }
            }
          }
        }
      case VehicleType.heavyHaul:
        final hh = heavyHaul;
        final depotObj = _objBySuffix('_1_position_depot');
        final strapsObj = _objBySuffix('_3_secure_straps');
        final transportObj = _objBySuffix('_4_transport_route');
        final inDepotZone = _missionManager.config.missionNumber == 7
            ? (hh.position.x >= 900.0 && hh.position.x <= 1700.0)
            : (depotObj != null && depotObj.containsPrimaryX(hh.position.x));
        if (depotObj != null && inDepotZone) {
          _missionManager.recordPickup(
            objectId: depotObj.id,
            objectType: 'zone',
            worldX: hh.position.x,
            targetObjectiveId: depotObj.id,
          );
        }
        if (hh.isCargoLoaded && hh.isCargoSecured) {
          if (strapsObj != null) {
            _missionManager.recordPickup(
              objectId: strapsObj.id,
              objectType: 'equipment',
              worldX: hh.position.x,
              targetObjectiveId: strapsObj.id,
            );
          }
          final inDeliveryZone = _missionManager.config.missionNumber == 7
              ? (hh.position.x >= 4300.0 && hh.position.x <= 5200.0)
              : (transportObj != null && transportObj.containsSecondaryX(hh.position.x));
          if (transportObj != null &&
              inDeliveryZone &&
              !hh.isRampFullyDeployed) {
            _missionManager.recordDelivery(
              objectId: transportObj.id,
              objectType: 'equipment',
              worldX: hh.position.x,
              targetObjectiveId: transportObj.id,
            );
          }
        }
      case VehicleType.mobileCrane:
        final mc = mobileCrane;
        final tracker = _missionManager.mission.objectiveTracker;
        final posObj = _objBySuffix('_1_position_site');
        final outriggerObj = _objBySuffix('_2_deploy_outriggers');
        final slewObj = _objBySuffix('_3_slew_lower_hook');
        final attachObj = _objBySuffix('_4_attach_load');
        final transportObj = _objBySuffix('_5_transport_beam');
        final inCranePad = _missionManager.config.missionNumber == 8
            ? (mc.position.x >= 1400.0 && mc.position.x <= 2100.0)
            : (posObj != null && posObj.containsPrimaryX(mc.position.x));
        if (posObj != null && inCranePad) {
          _missionManager.recordPickup(
            objectId: posObj.id,
            objectType: 'zone',
            worldX: mc.position.x,
            targetObjectiveId: posObj.id,
          );
        }
        final inOutriggerZone = _missionManager.config.missionNumber == 8
            ? (mc.position.x <= 2500.0)
            : (outriggerObj != null && outriggerObj.containsPrimaryX(mc.position.x));
        if (outriggerObj != null &&
            mc.isOutriggerDeployed &&
            inOutriggerZone) {
          _missionManager.recordDebrisClear(
            objectId: outriggerObj.id,
            objectType: 'stabilizer',
            worldX: mc.position.x,
            targetObjectiveId: outriggerObj.id,
          );
        }
        if (outriggerObj != null &&
            slewObj != null &&
            tracker.isObjectiveCompleted(outriggerObj.id) &&
            !tracker.isObjectiveCompleted(slewObj.id) &&
            (mc.superstructureRotationRad.abs() >= 0.08 ||
                mc.boomExtensionRatio >= 0.08) &&
            mc.cableLengthPx > 60.0) {
          final beam = physicsManager.getObject('steel_beam_01');
          final hookTip = mc.computeHookTipWorld();
          if (beam != null && (hookTip.x - beam.worldX).abs() <= 260.0) {
            _missionManager.recordPrecisionPlace(
              objectId: beam.id,
              objectType: beam.type,
              worldX: hookTip.x,
              targetObjectiveId: slewObj.id,
            );
          }
        }
        final inErectionZone = _missionManager.config.missionNumber == 8
            ? (mc.position.x >= 3800.0 && mc.position.x <= 5000.0)
            : (transportObj != null && transportObj.containsSecondaryX(mc.position.x));
        if (attachObj != null &&
            transportObj != null &&
            tracker.isObjectiveCompleted(attachObj.id) &&
            mc.isCarryingCargo &&
            mc.suspendedCargo!.id == 'steel_beam_01' &&
            mc.cableLengthPx <= 115.0 &&
            inErectionZone) {
          _missionManager.recordDelivery(
            objectId: 'steel_beam_01',
            objectType: 'steelBeam',
            worldX: mc.position.x,
            targetObjectiveId: transportObj.id,
          );
        }
      case VehicleType.cementMixer:
        break;
    }

    final liveVehicleX = vehicleManager.activeVehicleWorldX;
    if ((liveVehicleX - _lastSavedWorldX).abs() > 0.25 ||
        (resolvedCamX - _lastSavedCameraX).abs() > 0.5) {
      _worldStateDirty = true;
    }
  }

  /// Refreshes backdrop, terrain, and decoration layers once async Environment V2.1
  /// textures finish decoding into the shared image cache.
  void refreshEnvironmentV21Textures() {
    if (!isReady) return;
    final envImgs = game.assetRepository.environmentImages;
    backdrop.updateParallaxImages(
      game.assetRepository.getParallaxImages(envImgs),
    );
    if (terrainActive_) terrain.reskinAllSegments();
    if (_envSitePropsReady) {
      envSiteProps.updateObjectImages(
        game.assetRepository.getEnvironmentObjectImages(envImgs),
      );
    }
  }

  /// Refreshes backdrop, terrain, and deposit coverage after dynamic window/device resize.
  void syncViewportSpan() {
    if (!isReady) return;
    final camX = game.camera.viewfinder.position.x;
    final viewW = game.currentLogicalViewportWidth;
    backdrop.updateCameraSpan(camX, viewW);
    terrain.updateTerrainForViewport(
      cameraCenterX: camX,
      viewportWidth: viewW,
      excavatorX: excavator.position.x,
      force: true,
    );
    soilDeposits.updateCameraSpan(camX, viewW);
    _syncDecorationSpans(camX, viewW);
  }

  /// Updates excavator visual display mode, rig pose, and debug flags dynamically
  /// while preserving current horizontal position and active terrain segments.
  void applyConfig() {
    if (!isReady) return;

    final preservedX = excavator.position.x;
    final scene = _resolveCachedSprites();

    // Update terrain debug mode cleanly while preserving world-space soil deformation.
    terrain.removeFromParent();
    final updatedTerrain = TerrainComponent(
      config: _activeTerrainConfig,
      deformationStore: _deformationStore,
      showSegmentDebug: game.config.showTerrainDebug,
      showDiggingDebug: game.config.showDiggingDebug,
      surfaceProfileProvider: () => activeEnvironmentConfig.terrainProfile,
      terrainTextureResolver: (profile) =>
          game.assetRepository.getEnvironmentGroundImage(
            game.assetRepository.environmentImages,
            profile,
          ),
    );
    updatedTerrain.updateTerrainForViewport(
      cameraCenterX: game.camera.viewfinder.position.x,
      viewportWidth: game.currentLogicalViewportWidth,
      excavatorX: preservedX,
      force: true,
    );
    terrain = updatedTerrain;
    add(terrain);

    ground.removeFromParent();
    ground = GroundComponent(
      backdropProvidesGround: true,
      showGroundContactLine: game.config.showGroundContact,
      priority: 2,
    );
    add(ground);

    soilDeposits.removeFromParent();
    soilDeposits = SoilDepositComponent(
      store: _soilDepositStore,
      showDebug: game.config.showSoilDebug,
      priority: 3,
    );
    soilDeposits.updateCameraSpan(
      game.camera.viewfinder.position.x,
      game.currentLogicalViewportWidth,
    );
    add(soilDeposits);

    soilParticles.clear();
    soilParticles.removeFromParent();
    soilParticles = SoilPourParticleSystem(priority: 6);
    add(soilParticles);

    _bucketSoil?.setCapacity(game.config.bucketCapacity);
    _soilStateDirty = true;
    excavator.removeFromParent();
    excavator = _buildExcavator(scene, initialX: preservedX);
    add(excavator);
    vehicleManager.rebindExcavator(excavator);
    _syncVehicleMountingFor(
      game.config.developerDebugMode
          ? VehicleType.values.toSet()
          : _missionManager.config.requiredSceneVehicles,
    );
    dumpTruck.showDebugOverlay = game.config.developerDebugMode;
    telehandler.showDebugOverlay = game.config.developerDebugMode;
    backhoeLoader.showDebugOverlay = game.config.developerDebugMode;
    heavyHaul.showDebugOverlay = game.config.developerDebugMode;
    mobileCrane.showDebugOverlay = game.config.developerDebugMode;
  }

  void _restoreSavedVehicleStates(Map<String, dynamic> vs) {
    if (vs.isEmpty) return;
    final exX = (vs['excavator_x'] as num?)?.toDouble();
    if (exX != null && exX.isFinite) {
      excavator.position.x = exX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }
    final dtX = (vs['dump_truck_x'] as num?)?.toDouble();
    if (dtX != null && dtX.isFinite) {
      dumpTruck.position.x = dtX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }
    final thX = (vs['telehandler_x'] as num?)?.toDouble();
    if (thX != null && thX.isFinite) {
      telehandler.position.x = thX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }
    final bhX = (vs['backhoe_loader_x'] as num?)?.toDouble();
    if (bhX != null && bhX.isFinite) {
      backhoeLoader.position.x = bhX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }
    final hhX = (vs['heavy_haul_x'] as num?)?.toDouble();
    if (hhX != null && hhX.isFinite) {
      heavyHaul.position.x = hhX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }
    final mcX = (vs['mobile_crane_x'] as num?)?.toDouble();
    if (mcX != null && mcX.isFinite) {
      mobileCrane.position.x = mcX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }
    final cmxX = (vs['cement_mixer_x'] as num?)?.toDouble();
    if (cmxX != null && cmxX.isFinite) {
      cementMixer.position.x = cmxX.clamp(
        GameConstants.worldMinX,
        GameConstants.worldMaxX,
      );
    }

    final rawTh = vs['telehandler'];
    if (rawTh is Map<String, dynamic>) {
      ConstructionObjectPhysicalState? thPayload;
      if (rawTh['payload'] is Map<String, dynamic>) {
        try {
          thPayload = ConstructionObjectPhysicalState.fromJson(
            rawTh['payload'] as Map<String, dynamic>,
          );
        } catch (_) {}
      }
      telehandler.restoreKinematicState(
        pitchRad: (rawTh['pitch'] as num?)?.toDouble() ?? 0.0,
        extensionRatio: (rawTh['ext'] as num?)?.toDouble() ?? 0.0,
        tiltRad: (rawTh['tilt'] as num?)?.toDouble() ?? 0.0,
        outriggerRatio: (rawTh['outrigger'] as num?)?.toDouble() ?? 0.0,
      );
      telehandler.carriedPayload = thPayload;
      telehandler.hasDrivenForward = rawTh['driven_fwd'] as bool? ?? false;
      telehandler.hasDrivenReverse = rawTh['driven_rev'] as bool? ?? false;
      telehandler.hasPitchedBoom = rawTh['pitched_boom'] as bool? ?? false;
      telehandler.hasExtendedBoom = rawTh['ext_boom'] as bool? ?? false;
    }

    final rawBh = vs['backhoe'];
    if (rawBh is Map<String, dynamic>) {
      backhoeLoader.restoreKinematicState(
        frontArmRad: (rawBh['front_arm'] as num?)?.toDouble() ?? 0.0,
        frontBucketRad: (rawBh['front_bucket'] as num?)?.toDouble() ?? 0.0,
        rearBoomRad: (rawBh['rear_boom'] as num?)?.toDouble() ?? 0.0,
        rearDipperRad: (rawBh['rear_dipper'] as num?)?.toDouble() ?? 0.50,
        rearBucketRad: (rawBh['rear_bucket'] as num?)?.toDouble() ?? 0.0,
        stabilizerRatio: (rawBh['stab'] as num?)?.toDouble() ?? 0.0,
      );
      backhoeLoader.restoreSoilVolumes(
        front: (rawBh['front_vol'] as num?)?.toDouble() ?? 0.0,
        rear: (rawBh['rear_vol'] as num?)?.toDouble() ?? 0.0,
      );
    }

    final rawHh = vs['heavy_haul'];
    if (rawHh is Map<String, dynamic>) {
      ConstructionObjectPhysicalState? eq;
      if (rawHh['equipment'] is Map<String, dynamic>) {
        try {
          eq = ConstructionObjectPhysicalState.fromJson(
            rawHh['equipment'] as Map<String, dynamic>,
          );
        } catch (_) {}
      }
      heavyHaul.restoreKinematicState(
        articulationRad: (rawHh['art'] as num?)?.toDouble() ?? 0.0,
        rampRatio: (rawHh['ramp'] as num?)?.toDouble() ?? 0.0,
        cargoLoaded: rawHh['loaded'] as bool? ?? false,
        cargoSecured: rawHh['secured'] as bool? ?? false,
        equipment: eq,
      );
    }

    final rawMc = vs['mobile_crane'];
    if (rawMc is Map<String, dynamic>) {
      ConstructionObjectPhysicalState? cargo;
      if (rawMc['cargo'] is Map<String, dynamic>) {
        try {
          cargo = ConstructionObjectPhysicalState.fromJson(
            rawMc['cargo'] as Map<String, dynamic>,
          );
        } catch (_) {}
      }
      mobileCrane.restoreKinematicState(
        slewRad: (rawMc['slew'] as num?)?.toDouble() ?? 0.0,
        pitchRad: (rawMc['pitch'] as num?)?.toDouble() ?? 0.20,
        extensionRatio: (rawMc['ext'] as num?)?.toDouble() ?? 0.0,
        cableLen: (rawMc['cable'] as num?)?.toDouble() ?? 40.0,
        outriggerRatio: (rawMc['outrigger'] as num?)?.toDouble() ?? 0.0,
        cargo: cargo,
      );
    }
  }

  /// Captures a consistent serialized snapshot of bucket soil, mounds, vehicle payloads, and accounting.
  SoilStateSnapshot buildSoilStateSnapshot() {
    final bucket =
        _bucketSoil ??
        ExcavatorBucketSoil(maxCapacity: game.config.bucketCapacity);
    final vehStates = <String, dynamic>{
      'excavator_x': excavator.position.x,
      'dump_truck_x': dumpTruck.position.x,
      'telehandler_x': telehandler.position.x,
      'backhoe_loader_x': backhoeLoader.position.x,
      'heavy_haul_x': heavyHaul.position.x,
      'mobile_crane_x': mobileCrane.position.x,
      'cement_mixer_x': cementMixer.position.x,
      'telehandler': {
        'pitch': telehandler.boomPitchRad,
        'ext': telehandler.boomExtensionRatio,
        'tilt': telehandler.forkTiltRad,
        'outrigger': telehandler.outriggerDeployRatio,
        'driven_fwd': telehandler.hasDrivenForward,
        'driven_rev': telehandler.hasDrivenReverse,
        'pitched_boom': telehandler.hasPitchedBoom,
        'ext_boom': telehandler.hasExtendedBoom,
        if (telehandler.carriedPayload != null)
          'payload': telehandler.carriedPayload!.toJson(),
      },
      'backhoe': {
        'front_vol': backhoeLoader.frontSoilVolume,
        'rear_vol': backhoeLoader.rearSoilVolume,
        'front_arm': backhoeLoader.frontArmAngleRad,
        'front_bucket': backhoeLoader.frontBucketAngleRad,
        'rear_boom': backhoeLoader.rearBoomAngleRad,
        'rear_dipper': backhoeLoader.rearDipperAngleRad,
        'rear_bucket': backhoeLoader.rearBucketAngleRad,
        'stab': backhoeLoader.stabilizerDeployRatio,
      },
      'heavy_haul': {
        'art': heavyHaul.articulationAngleRad,
        'ramp': heavyHaul.rampDeployRatio,
        'loaded': heavyHaul.isCargoLoaded,
        'secured': heavyHaul.isCargoSecured,
        if (heavyHaul.carriedEquipment != null)
          'equipment': heavyHaul.carriedEquipment!.toJson(),
      },
      'mobile_crane': {
        'slew': mobileCrane.superstructureRotationRad,
        'pitch': mobileCrane.boomPitchRad,
        'ext': mobileCrane.boomExtensionRatio,
        'cable': mobileCrane.cableLengthPx,
        'outrigger': mobileCrane.outriggerDeployRatio,
        if (mobileCrane.suspendedCargo != null)
          'cargo': mobileCrane.suspendedCargo!.toJson(),
      },
    };
    return SoilStateSnapshot(
      worldGeneration: _worldStateArchiveBackend.activeGeneration,
      bucketVolume: bucket.currentVolume,
      bucketCapacity: bucket.maxCapacity,
      bucketCategory: bucket.category,
      deposits: _soilDepositStore.toPersistedDeposits(
        evaluateReferenceSurfaceY: _initialized
            ? terrain.generator.evaluateSurfaceY
            : null,
      ),
      nextDepositSeq: _soilDepositStore.nextDepositSeq,
      cumulativeAddedVolume: _soilDepositStore.cumulativeAddedVolume,
      totalCollectedTracked: _totalCollectedDuringSession,
      totalDumpedTracked: _totalDumpedDuringSession,
      inTransferVolume: 0.0,
      truckCargoVolume: dumpTruck.cargoVolume,
      truckBedAngleRad: dumpTruck.bedAngleRad,
      activeVehicleType: vehicleManager.activeVehicleType.name,
      vehicleStates: vehStates,
      physicsObjects: [
        for (final o in physicsManager.objects.values) o.toJson(),
      ],
    );
  }

  /// Captures the active vehicle's live world position & camera state for current generation.
  WorldStateSnapshot buildWorldStateSnapshot() {
    final activeComp = vehicleManager.activeVehicleComponent;
    return WorldStateSnapshot(
      generation: _worldStateArchiveBackend.activeGeneration,
      phase: WorldStatePhase.ready,
      excavatorWorldX: activeComp.position.x,
      excavatorGroundY: terrainActive_
          ? terrain.getTrackSupportHeightAt(activeComp.position.x)
          : GameConstants.groundSurfaceY,
      cameraX: game.camera.viewfinder.position.x,
      cameraFollowEnabled: game.config.cameraFollowEnabled,
    );
  }

  /// Queues a non-blocking atomic checkpoint of soil state if dirty (or forced).
  void queueSoilStateCheckpoint({bool force = false}) {
    if (!_initialized || _worldResetInProgress) return;
    if (!force && !_soilStateDirty) return;
    if (_soilStateArchiveBackend.queueSave(buildSoilStateSnapshot())) {
      _soilStateDirty = false;
    }
  }

  /// Queues a non-blocking atomic checkpoint of excavator world position if dirty.
  void queueWorldStateCheckpoint({bool force = false}) {
    if (!_initialized || _worldResetInProgress) return;
    if (!force && !_worldStateDirty) return;
    final snap = buildWorldStateSnapshot();
    if (_worldStateArchiveBackend.queueSave(snap)) {
      _lastSavedWorldX = snap.excavatorWorldX;
      _lastSavedCameraX = snap.cameraX;
      _worldStateDirty = false;
    }
  }

  /// Repositions excavator & camera smoothly when switching to another mission
  /// while strictly preserving existing terrain deformation, bucket soil, and mounds.
  void _handleMissionWorldActivated(MissionConfig nextConfig) {
    if (!_initialized || _worldResetInProgress) return;

    game.releaseAllInputs();
    excavator.carriedMaterialType = null;
    telehandler.resetForWorldReset();
    backhoeLoader.resetForWorldReset();
    heavyHaul.resetForWorldReset();
    mobileCrane.resetForWorldReset();
    dumpTruck.setBedAngle(0.0);
    if (nextConfig.missionNumber != 4) {
      dumpTruck.clearCargo();
    }
    _registerObjectsForMission(nextConfig);

    final targetVehicle = nextConfig.resolvedAssignedVehicle;
    final requiredVehicles = nextConfig.requiredSceneVehicles;
    final sceneVisible = game.config.developerDebugMode
        ? VehicleType.values.toSet()
        : requiredVehicles;
    final targetX = nextConfig.startingVehicleX
        .clamp(GameConstants.worldMinX, GameConstants.worldMaxX)
        .toDouble();

    for (final vType in requiredVehicles) {
      final comp = _getVehicleComponent(vType);
      final vx = nextConfig
          .spawnXForVehicle(vType)
          .clamp(GameConstants.worldMinX, GameConstants.worldMaxX)
          .toDouble();
      comp.position.x = vx;
      _setVehicleGroundHeight(comp, terrain.getTrackSupportHeightAt(vx));
    }

    vehicleManager.selectVehicle(
      targetVehicle,
      visibleVehicles: sceneVisible,
    );
    _syncVehicleMountingFor(sceneVisible);
    for (final vType in sceneVisible) {
      unawaited(ensureVehicleAssetsReady(vType));
    }

    final camX = game.config.cameraFollowEnabled
        ? targetX.clamp(GameConstants.cameraMinX, GameConstants.cameraMaxX)
        : targetX.clamp(GameConstants.cameraMinX, GameConstants.cameraMaxX);
    game.camera.viewfinder.position = Vector2(
      camX,
      game.camera.viewfinder.position.y,
    );

    final viewW = game.currentLogicalViewportWidth;
    backdrop.updateCameraSpan(camX, viewW);
    terrain.updateTerrainForViewport(
      cameraCenterX: camX,
      viewportWidth: viewW,
      excavatorX: targetX,
      force: true,
    );
    soilDeposits.updateCameraSpan(camX, viewW);
    _applyEnvironmentProfile(nextConfig.environment);
    _syncDecorationSpans(camX, viewW);
    _soilStateDirty = true;
    _worldStateDirty = true;
    queueSoilStateCheckpoint(force: true);
    queueWorldStateCheckpoint(force: true);
  }

  /// Queues a non-blocking atomic checkpoint of mission & campaign progress if dirty.
  void queueMissionStateCheckpoint({bool force = false}) {
    if (!_initialized || _worldResetInProgress) return;
    _missionManager.queueCheckpoint(force: force);
    _campaignManager.queueCampaignCheckpoint(force: force);
  }

  Future<T> _serializePersistenceOp<T>(Future<T> Function() action) {
    final next = _serialPersistenceChain.then((_) => action());
    _serialPersistenceChain = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Checkpoints dirty terrain, soil, campaign, mission, and world position and flushes all archives.
  Future<void> flushPersistentState({bool checkpointDirty = true}) {
    return _serializePersistenceOp<void>(() async {
      if (_worldResetInProgress) return;
      if (checkpointDirty && _initialized) {
        if (_soilStateDirty) {
          queueSoilStateCheckpoint();
        }
        if (_worldStateDirty) {
          queueWorldStateCheckpoint();
        }
        if (_campaignManager.isDirty || _missionManager.isDirty) {
          queueMissionStateCheckpoint();
        }
      }
      await Future.wait([
        _deformationStore.flushPendingArchiveWrites(
          checkpointHot: checkpointDirty,
        ),
        _soilStateArchiveBackend.flushPending(),
        _worldStateArchiveBackend.flushPending(),
        _missionArchiveBackend.flushPending(),
        _campaignArchiveBackend.flushPending(),
      ]);
    });
  }

  /// Coordinated generational RESET WORLD transaction.
  ///
  /// Stages reset intent before purging terrain/soil/mission/campaign files so any
  /// pre-commit failure leaves the previous world & campaign intact, while an
  /// interrupted reset completes safely on startup.
  Future<bool> resetWorldSafely() {
    return _serializePersistenceOp<bool>(() async {
      if (!_initialized) return false;
      _worldResetInProgress = true;
      try {
        game.releaseAllInputs();

        // Phase 1: Stage reset intent durably & bump active generation
        final staged = await _worldStateArchiveBackend.beginResetTransaction();
        if (!staged) {
          // Pre-commit failure -> previous world remains intact
          return false;
        }

        // Phase 2: Fence & purge all persisted soil, terrain, mission, and campaign archives
        await _soilStateArchiveBackend.purgeAndAdvanceGeneration(
          _worldStateArchiveBackend.activeGeneration,
        );
        await _missionArchiveBackend.purgeAndAdvanceGeneration(
          _worldStateArchiveBackend.activeGeneration,
        );
        await _campaignArchiveBackend.purgeAndAdvanceGeneration(
          _worldStateArchiveBackend.activeGeneration,
        );
        await _deformationStore.archiveBackend.purgePersistedArchive();
        _deformationStore.clear();

        // Phase 3: Commit clean generation at ready phase
        final committed = await _worldStateArchiveBackend
            .commitResetTransaction();

        // Phase 4: Reinitialize live world components & clean campaign state at spawn X = 0
        _bucketSoil?.clear();
        excavator.bucketSoil.clear();
        excavator.carriedMaterialType = null;
        excavator.attachmentManager.resetToDefault();
        excavator.setActiveDumping(false);
        dumpTruck.resetForWorldReset();
        telehandler.resetForWorldReset();
        backhoeLoader.resetForWorldReset();
        heavyHaul.resetForWorldReset();
        mobileCrane.resetForWorldReset();
        vehicleManager.selectVehicle(
          VehicleType.excavator,
          visibleVehicles: {VehicleType.excavator},
        );
        _syncVehicleMountingFor({VehicleType.excavator});
        _soilDepositStore.clear();
        soilParticles.clear();
        _campaignManager.resetForWorldReset(
          _worldStateArchiveBackend.activeGeneration,
        );
        _registerObjectsForMission(_missionManager.config);

        _totalCollectedDuringSession = 0.0;
        _totalDumpedDuringSession = 0.0;
        _truckLoadSeq = 0;
        _truckDumpSeq = 0;
        lastRemovedVolumePerUpdate = 0.0;
        lastDepositedVolumePerUpdate = 0.0;
        _prevBucketTipWorld = null;
        _prevBucketAngleDeg = null;
        _soilStateDirty = false;
        _worldStateDirty = false;

        final spawnX = GameConstants.defaultExcavatorX;
        game.camera.viewfinder.position = Vector2(0.0, 0.0);
        backdrop.updateCameraSpan(0.0, game.currentLogicalViewportWidth);

        terrain.removeFromParent();
        final freshTerrain = TerrainComponent(
          config: _activeTerrainConfig,
          deformationStore: _deformationStore,
          showSegmentDebug: game.config.showTerrainDebug,
          showDiggingDebug: game.config.showDiggingDebug,
          surfaceProfileProvider: () => activeEnvironmentConfig.terrainProfile,
        );
        freshTerrain.updateTerrainForViewport(
          cameraCenterX: 0.0,
          viewportWidth: game.currentLogicalViewportWidth,
          excavatorX: spawnX,
          force: true,
        );
        terrain = freshTerrain;
        add(terrain);

        soilDeposits.updateCameraSpan(0.0, game.currentLogicalViewportWidth);
        _applyEnvironmentProfile(activeEnvironmentConfig);
        _syncDecorationSpans(0.0, game.currentLogicalViewportWidth);

        final spawnGroundY = terrain.getTrackSupportHeightAt(spawnX);
        excavator.stopMovementAndClearInput();
        excavator.position.x = spawnX;
        excavator.groundY = spawnGroundY;
        excavator.position.y = spawnGroundY;
        excavator.setTerrainGradeAngle(0.0);
        excavator.updatePose(const ExcavatorRigPose.defaultPose());
        _lastSavedWorldX = spawnX;
        _lastSavedCameraX = 0.0;

        game.syncPoseFromExcavator(const ExcavatorRigPose.defaultPose());
        return committed;
      } finally {
        _worldResetInProgress = false;
      }
    });
  }

  double _tryDumpBucketSoil(double dt) {
    if (!excavator.bucketSoil.hasSoil) return 0.0;
    if (!excavator.isBucketOrientedForDumping) return 0.0;

    final dischargeWorld = excavator.computeBucketDischargeWorld();
    if (!dischargeWorld.x.isFinite ||
        !dischargeWorld.y.isFinite ||
        dischargeWorld.x < excavator.minWorldX ||
        dischargeWorld.x > excavator.maxWorldX) {
      return 0.0;
    }

    final terrainSurfaceAtDischarge = terrain.getGroundHeightAt(
      dischargeWorld.x,
    );
    final tipWorld = excavator.computeBucketTipWorld();
    final terrainSurfaceAtTip = terrain.getGroundHeightAt(tipWorld.x);

    // Prevent dumping through solid terrain or while bucket mouth is underground.
    if (dischargeWorld.y >= terrainSurfaceAtDischarge - 1.0 ||
        tipWorld.y > terrainSurfaceAtTip + 8.0) {
      return 0.0;
    }

    final safeDumpDt = dt.clamp(0.0, 0.05);
    final bucketBefore = excavator.bucketSoil.currentVolume;
    final requested = math.min(
      bucketBefore,
      game.config.bucketDumpRate * safeDumpDt,
    );
    final removed = excavator.bucketSoil.remove(requested);
    if (removed <= 0.0) return 0.0;

    final deposit = _soilDepositStore.addDeposit(
      worldX: dischargeWorld.x,
      baseGroundY: terrainSurfaceAtDischarge,
      groundRelativeOffset:
          terrainSurfaceAtDischarge -
          terrain.generator.evaluateSurfaceY(dischargeWorld.x),
      volume: removed,
      category: excavator.bucketSoil.category,
    );
    if (deposit != null) {
      _soilStateDirty = true;
      _missionManager.recordDump(
        dischargedVolume: removed,
        dischargeWorldX: dischargeWorld.x,
        bucketVolumeBeforeDump: bucketBefore,
      );
    }
    return removed;
  }

  ({Sprite? backdropSprite, ExcavatorSpriteSet spriteSet})
  _resolveCachedSprites() {
    final repo = game.assetRepository;
    final images = game.images;

    final backdropImg = repo.getImage(images, 'construction_site_backdrop');
    final backdropSprite = backdropImg != null ? Sprite(backdropImg) : null;
    final spriteSet = repo.getComponentSprites(images);
    return (backdropSprite: backdropSprite, spriteSet: spriteSet);
  }

  ExcavatorComponent _buildExcavator(
    ({Sprite? backdropSprite, ExcavatorSpriteSet spriteSet}) scene, {
    required double initialX,
  }) {
    final terrainY = terrain.getTrackSupportHeightAt(initialX);
    return ExcavatorComponent(
      position: Vector2(initialX, terrainY),
      groundY: terrainY,
      priority: 5,
      realVisualSprite: scene.spriteSet.fallbackIllustration,
      componentSprites: scene.spriteSet,
      manifest: _manifest ?? game.assetRepository.cachedComponentManifest,
      pivotConfig: ExcavatorPivotConfig(
        showDebugPivots: game.config.showDebugPivots,
      ),
      rigPose: game.config.rigPose,
      operatorInput: game.operatorInput,
      bucketCapacity: game.config.bucketCapacity,
      bucketSoil: _bucketSoil,
      moveSpeed: game.config.moveSpeed,
      acceleration: game.config.acceleration,
      deceleration: game.config.deceleration,
      useModularPartsOnly:
          game.config.forceModularView &&
          !scene.spriteSet.hasCoreArticulatedParts,
      useCompleteFallback: game.config.useCompleteFallback,
      showGroundContactLine: game.config.showGroundContact,
      showHydraulicMarkers: game.config.showHydraulicMarkers,
      showBucketTipMarker: game.config.showBucketTipMarker,
      showBucketCollisionBounds: game.config.showBucketCollisionBounds,
      showReachEnvelope: game.config.showReachEnvelope,
      showDeformationRadius: game.config.showDiggingDebug,
      deformationRadius: _terrainConfig.deformationRadius,
      showRiggingDebugInfo: game.config.showRiggingDebugInfo,
      onPoseChanged: game.syncPoseFromExcavator,
    );
  }
}

/// Renders detached excavator attachments resting at their actual world positions.
class _DetachedAttachmentsLayer extends PositionComponent {
  _DetachedAttachmentsLayer({
    required this.worldRef,
    super.priority = 4,
  });

  final ConstructionWorld worldRef;

  static final Paint _bodyPaint = Paint()..color = const Color(0xFF455A64);
  static final Paint _accentPaint = Paint()..color = const Color(0xFFFFB300);
  static final Paint _strokePaint = Paint()
    ..color = const Color(0xFF1C262B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;

  @override
  void render(Canvas canvas) {
    final detached = worldRef.excavator.attachmentManager.detachedAttachments;
    if (detached.isEmpty) return;

    for (final rec in detached.values) {
      final cx = rec.worldX;
      final gy = rec.groundY;
      canvas.save();
      canvas.translate(cx, gy);

      switch (rec.type) {
        case ExcavatorAttachmentType.standardBucket:
          final bucketRect = RRect.fromRectAndRadius(
            const Rect.fromLTWH(-18, -22, 36, 22),
            const Radius.circular(4),
          );
          canvas.drawRRect(bucketRect, _bodyPaint);
          canvas.drawRRect(bucketRect, _strokePaint);
          // Coupler ears
          canvas.drawRect(const Rect.fromLTWH(-10, -28, 20, 6), _accentPaint);
        case ExcavatorAttachmentType.hydraulicBreaker:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-12, -32, 24, 24),
              const Radius.circular(3),
            ),
            _accentPaint,
          );
          canvas.drawRect(const Rect.fromLTWH(-4, -8, 8, 8), _bodyPaint);
        case ExcavatorAttachmentType.grapple:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-16, -24, 32, 16),
              const Radius.circular(4),
            ),
            _bodyPaint,
          );
          canvas.drawLine(const Offset(-14, -8), const Offset(-8, 0), _strokePaint);
          canvas.drawLine(const Offset(14, -8), const Offset(8, 0), _strokePaint);
        default:
          canvas.drawRect(const Rect.fromLTWH(-14, -18, 28, 18), _bodyPaint);
      }
      canvas.restore();
    }
  }
}
