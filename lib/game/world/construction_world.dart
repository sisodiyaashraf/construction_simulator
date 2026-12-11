import 'dart:async';
import 'dart:math' as math;
import 'package:flame/components.dart';
import '../../core/constants/game_constants.dart';
import '../../data/models/excavator_component_metadata.dart';
import '../../data/repositories/game_asset_repository.dart';
import '../components/construction_object/construction_object_component.dart';
import '../components/construction_object/construction_object_layout.dart';
import '../components/construction_object/physics/construction_object_physical_state.dart';
import '../components/construction_object/physics/construction_object_physics_manager.dart';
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
import '../components/vehicles/dump_truck/dump_truck_component.dart';
import '../components/vehicles/telehandler/telehandler_component.dart';
import '../components/vehicles/vehicle_manager.dart';
import '../components/vehicles/vehicle_type.dart';
import '../construction_game.dart';
import '../missions/campaign_archive.dart';
import '../missions/campaign_config.dart';
import '../missions/campaign_manager.dart';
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
    required this.bucketRemainingCapacity,
    required this.totalDepositedVolume,
    required this.totalCollectedDuringSession,
    required this.totalDumpedDuringSession,
  });

  final double totalExcavatedFromTerrain;
  final double bucketStoredVolume;
  final double truckCargoVolume;
  final double bucketRemainingCapacity;
  final double totalDepositedVolume;
  final double totalCollectedDuringSession;
  final double totalDumpedDuringSession;

  double get accountedOutputVolume =>
      bucketStoredVolume + truckCargoVolume + totalDepositedVolume;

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
      final defaults = MissionRegistry.defaultCampaignMissions();
      final list = <MissionConfig>[
        missionConfig,
        for (final m in defaults)
          if (m.missionId != missionConfig.missionId) m,
      ];
      resolvedCampaignCfg = CampaignConfig(
        registry: MissionRegistry(missions: list),
      );
    } else {
      resolvedCampaignCfg = CampaignConfig();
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
  }

  final TerrainConfig _terrainConfig;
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

  double get totalCollectedDuringSession => _totalCollectedDuringSession;
  double get totalDumpedDuringSession => _totalDumpedDuringSession;

  late final AttachmentInteractionController attachmentController =
      AttachmentInteractionController(
    excavator: excavator,
    attachmentManager: excavator.attachmentManager,
    missionManager: _missionManager,
  );

  bool equipAttachment(ExcavatorAttachmentType targetType) {
    return excavator.attachmentManager.equipAttachment(targetType);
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

  /// Transfers soil cleanly from Excavator bucket to Dump Truck cargo bed without soil loss.
  bool transferSoilFromBucketToTruck() {
    if (_bucketSoil == null || _bucketSoil!.isEmpty) return false;
    final bucketTip = excavator.computeBucketTipWorld();
    final truckCenter = dumpTruck.position;
    final dist = (bucketTip - Vector2(truckCenter.x, truckCenter.y - 60)).length;
    if (dist > 220.0) return false;

    final toTransfer = _bucketSoil!.currentVolume;
    final accepted = dumpTruck.loadCargo(toTransfer, materialType: _bucketSoil!.category.name);
    if (accepted > 0) {
      _bucketSoil!.remove(accepted);
      _soilStateDirty = true;
      return true;
    }
    return false;
  }

  /// Returns complete cross-system soil conservation metrics across terrain, bucket, truck, and deposits.
  SoilAccountingSnapshot getSoilAccounting() {
    final stored = _bucketSoil?.currentVolume ?? 0.0;
    final remaining = _bucketSoil?.remainingCapacity ?? 0.0;
    final truckCargo = dumpTruck.cargoVolume;
    return SoilAccountingSnapshot(
      totalExcavatedFromTerrain: _deformationStore.totalExcavatedVolume,
      bucketStoredVolume: stored,
      truckCargoVolume: truckCargo,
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
    );
    backdrop.updateCameraSpan(initialCamX, game.currentLogicalViewportWidth);
    await add(backdrop);

    terrain = TerrainComponent(
      config: _terrainConfig,
      deformationStore: _deformationStore,
      showSegmentDebug: game.config.showTerrainDebug,
      showDiggingDebug: game.config.showDiggingDebug,
      surfaceProfileProvider: () => activeEnvironmentConfig.terrainProfile,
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

    for (final obj in _missionManager.config.objectives) {
      if (obj.targetObjectId != null) {
        physicsManager.registerObject(ConstructionObjectPhysicalState(
          id: obj.targetObjectId!,
          type: obj.targetObjectType ?? 'concreteRubble',
          worldX: ((obj.minX ?? 0.0) + (obj.maxX ?? 0.0)) * 0.5,
          groundY: GameConstants.groundSurfaceY,
          width: 40.0,
          height: 40.0,
          isBreakable: obj.type == ConstructionObjectiveType.obstacleClearing,
          isGrippable: obj.type == ConstructionObjectiveType.materialTransport ||
              obj.type == ConstructionObjectiveType.precisionPlacement,
        ));
      }
    }
    missionZones = MissionZonesComponent(
      missionManager: _missionManager,
      priority: 4,
    );
    await add(missionZones);

    soilParticles = SoilPourParticleSystem(priority: 6);
    await add(soilParticles);

    excavator = _buildExcavator(scene, initialX: initialX);
    await add(excavator);

    final dumpTruckSprites = _resolveDumpTruckSprites();
    dumpTruck = DumpTruckComponent(
      position: Vector2(initialX + 350.0, GameConstants.groundSurfaceY),
      componentSprites: dumpTruckSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(dumpTruck);

    final telehandlerSprites = _resolveTelehandlerSprites();
    telehandler = TelehandlerComponent(
      position: Vector2(initialX + 700.0, GameConstants.groundSurfaceY),
      componentSprites: telehandlerSprites,
      showDebugOverlay: game.config.developerDebugMode,
    );
    await add(telehandler);

    vehicleManager = VehicleManager(
      excavator: excavator,
      dumpTruck: dumpTruck,
      telehandler: telehandler,
    );

    if (restoredSoil != null &&
        restoredSoil.worldGeneration ==
            _worldStateArchiveBackend.activeGeneration) {
      dumpTruck.setCargoState(restoredSoil.truckCargoVolume);
      dumpTruck.setBedAngle(restoredSoil.truckBedAngleRad);
      if (restoredSoil.activeVehicleType == 'dumpTruck') {
        vehicleManager.selectVehicle(VehicleType.dumpTruck);
      } else if (restoredSoil.activeVehicleType == 'telehandler') {
        vehicleManager.selectVehicle(VehicleType.telehandler);
      }
    }

    _lastSavedWorldX = initialX;
    _lastSavedCameraX = initialCamX;
    _worldStateDirty = false;
    _initialized = true;
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.complete();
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
    final rod = s(GameAssetRepository.idDumpTruckPistonRod);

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
    if (rod != null) map['dumptruck_piston_rod'] = rod;
    return map;
  }

  Map<String, Sprite>? _resolveTelehandlerSprites() {
    if (!game.assetRepository.isLoaded(game.images, GameAssetRepository.idTelehandlerChassis)) {
      return null;
    }
    Sprite? s(String id) {
      final img = game.assetRepository.getImage(game.images, id);
      return img != null ? Sprite(img) : null;
    }
    final ch = s(GameAssetRepository.idTelehandlerChassis);
    final cab = s(GameAssetRepository.idTelehandlerCab);
    final bb = s(GameAssetRepository.idTelehandlerBoomBase);
    final bi = s(GameAssetRepository.idTelehandlerBoomInner);
    final fk = s(GameAssetRepository.idTelehandlerForkCarriage);
    final fw = s(GameAssetRepository.idTelehandlerFrontWheel);
    final rw = s(GameAssetRepository.idTelehandlerRearWheel);
    final out = s(GameAssetRepository.idTelehandlerOutrigger);

    if (ch == null || cab == null || bb == null || bi == null || fk == null) {
      return null;
    }
    final map = <String, Sprite>{
      'telehandler_chassis': ch,
      'telehandler_cab': cab,
      'telehandler_boom_base': bb,
      'telehandler_boom_inner': bi,
      'telehandler_fork_carriage': fk,
    };
    if (fw != null) map['telehandler_front_wheel'] = fw;
    if (rw != null) map['telehandler_rear_wheel'] = rw;
    if (out != null) map['telehandler_outrigger'] = out;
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
    if (game.operatorInput.dig && !excavator.bucketSoil.isFull) {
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
    if (game.operatorInput.dump && !dugThisStep) {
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
    excavator.setActiveDumping(lastDepositedVolumePerUpdate > 0.0);

    // Sync live mission HUD observations (current depth inside zone & carried soil).
    final tipDepthInTerrain = _deformationStore.getDepthDeltaAtWorldX(
      curBucketTip.x,
    );
    _missionManager.updateLiveObservations(
      bucketSoilVolume: excavator.bucketSoil.currentVolume,
      bucketTipWorldX: curBucketTip.x,
      terrainDepthAtTipPx: tipDepthInTerrain,
    );

    // Keep excavator tracks supported along continuous road grade and pass
    // longitudinal grade across track footprint for subtle damped chassis suspension.
    final terrainY = terrain.getTrackSupportHeightAt(excavator.position.x);
    final rearSupportY = terrain.getTrackSupportHeightAt(
      excavator.position.x - 48.0,
    );
    final frontSupportY = terrain.getTrackSupportHeightAt(
      excavator.position.x + 48.0,
    );
    excavator.setTerrainGradeAngle(
      math.atan2(frontSupportY - rearSupportY, 96.0),
    );
    if (excavator.groundY != terrainY) {
      excavator.groundY = terrainY;
      excavator.position.y = terrainY;
    }

    if ((excavator.position.x - _lastSavedWorldX).abs() > 0.25 ||
        (resolvedCamX - _lastSavedCameraX).abs() > 0.5) {
      _worldStateDirty = true;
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
      config: _terrainConfig,
      deformationStore: _deformationStore,
      showSegmentDebug: game.config.showTerrainDebug,
      showDiggingDebug: game.config.showDiggingDebug,
      surfaceProfileProvider: () => activeEnvironmentConfig.terrainProfile,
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
  }

  /// Captures a consistent serialized snapshot of bucket soil, mounds, and accounting.
  SoilStateSnapshot buildSoilStateSnapshot() {
    final bucket =
        _bucketSoil ??
        ExcavatorBucketSoil(maxCapacity: game.config.bucketCapacity);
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
    );
  }

  /// Captures the excavator's live world position & camera state for current generation.
  WorldStateSnapshot buildWorldStateSnapshot() {
    return WorldStateSnapshot(
      generation: _worldStateArchiveBackend.activeGeneration,
      phase: WorldStatePhase.ready,
      excavatorWorldX: excavator.position.x,
      excavatorGroundY: excavator.groundY,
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
    final targetX = nextConfig.startingExcavatorX
        .clamp(GameConstants.worldMinX, GameConstants.worldMaxX)
        .toDouble();
    final supportY = terrain.getTrackSupportHeightAt(targetX);
    excavator.stopMovementAndClearInput();
    excavator.position.x = targetX;
    excavator.groundY = supportY;
    excavator.position.y = supportY;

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
    _worldStateDirty = true;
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
        excavator.attachmentManager.resetToDefault();
        excavator.setActiveDumping(false);
        dumpTruck.clearCargo();
        dumpTruck.setBedAngle(0.0);
        telehandler.releaseInputs();
        telehandler.restoreKinematicState();
        telehandler.carriedPayload = null;
        vehicleManager.selectVehicle(VehicleType.excavator);
        _soilDepositStore.clear();
        soilParticles.clear();
        _campaignManager.resetForWorldReset(
          _worldStateArchiveBackend.activeGeneration,
        );

        _totalCollectedDuringSession = 0.0;
        _totalDumpedDuringSession = 0.0;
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
          config: _terrainConfig,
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
