import 'dart:async';
import 'dart:math' as math;
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../core/config/game_config.dart';
import '../core/constants/game_constants.dart';
import '../core/monetization/monetization_service.dart';
import '../data/repositories/game_asset_repository.dart';
import '../systems/audio/game_audio.dart';
import '../systems/input/excavator_operator_input.dart';
import 'camera/game_camera.dart';
import 'components/excavator/excavator_rig_pose.dart';
import 'components/vehicles/dump_truck/dump_truck_component.dart';
import 'components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'components/vehicles/telehandler/telehandler_component.dart';
import 'components/vehicles/vehicle_manager.dart';
import 'components/vehicles/vehicle_registry.dart';
import 'components/vehicles/vehicle_type.dart';
import 'missions/campaign_archive.dart';
import 'missions/campaign_config.dart';
import 'missions/campaign_manager.dart';
import 'missions/mission_archive.dart';
import 'missions/mission_config.dart';
import 'missions/mission_manager.dart';
import 'missions/mission_state.dart';
import 'world/construction_world.dart';
import 'world/terrain/soil_state_archive.dart';
import 'world/terrain/terrain_config.dart';
import 'world/terrain/terrain_region_archive.dart';
import 'world/terrain/world_state_archive.dart';

/// Immutable per-frame mini-map tracking snapshot derived from live world state.
class MapTrackingState {
  const MapTrackingState({
    this.vehicleType = VehicleType.excavator,
    this.worldX = 0.0,
    this.worldY = 0.0,
    this.velocityX = 0.0,
    this.headingRadians = 0.0,
    this.terrainProfileOffsets = const <double>[],
    this.modifiedTerrainSamples = 0,
  });

  final VehicleType vehicleType;
  final double worldX;
  final double worldY;
  final double velocityX;
  final double headingRadians;

  /// Sampled ground-height offsets (`surfaceY - baseGroundY`, positive = deeper pit)
  /// across the active mission's world bounds for side-view mini-map rendering.
  final List<double> terrainProfileOffsets;
  final int modifiedTerrainSamples;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapTrackingState &&
          other.vehicleType == vehicleType &&
          other.worldX == worldX &&
          other.worldY == worldY &&
          other.velocityX == velocityX &&
          other.headingRadians == headingRadians &&
          other.modifiedTerrainSamples == modifiedTerrainSamples &&
          identical(other.terrainProfileOffsets, terrainProfileOffsets);

  @override
  int get hashCode => Object.hash(
    vehicleType,
    worldX,
    worldY,
    velocityX,
    headingRadians,
    modifiedTerrainSamples,
  );
}

/// Immutable lightweight telemetry snapshot throttled for debug & HUD readouts.
class ExcavatorTelemetry {
  const ExcavatorTelemetry({
    this.worldX = 0.0,
    this.worldY = GameConstants.groundSurfaceY,
    this.velocityX = 0.0,
    this.bucketTipX = 0.0,
    this.bucketTipY = 0.0,
    this.cameraX = 0.0,
    this.activeSegmentCount = 0,
    this.totalGeneratedSegments = 0,
    this.terrainMinX = 0.0,
    this.terrainMaxX = 0.0,
    this.groundHeightAtExcavator = GameConstants.groundSurfaceY,
    this.isDiggingActive = false,
    this.isDumpingActive = false,
    this.isBucketDumpOriented = false,
    this.modifiedTerrainSamples = 0,
    this.maxDigDepthPx = 0.0,
    this.deformationRadiusPx = 46.0,
    this.bucketSoilVolume = 0.0,
    this.bucketCapacity = GameConstants.defaultBucketCapacity,
    this.bucketFillPercentage = 0.0,
    this.soilRemovedPerUpdate = 0.0,
    this.soilDepositedPerUpdate = 0.0,
    this.totalDepositedSoil = 0.0,
    this.activeSoilPileCount = 0,
    this.pose = const ExcavatorRigPose.defaultPose(),
    this.environmentType = 'foundationSite',
    this.renderedDecorations = 0,
    this.decorationCullRefreshes = 0,
    this.activeVehicleType = 'excavator',
    this.truckCargoVolume = 0.0,
    this.truckCargoCapacity = 10000.0,
    this.truckBedAngleDeg = 0.0,
    this.telehandlerBoomPitchDeg = 0.0,
    this.telehandlerExtensionPercent = 0.0,
    this.telehandlerForkTiltDeg = 0.0,
    this.telehandlerPayloadId,
    this.backhoeStabilizersDeployed = false,
    this.backhoeRearSoilVolume = 0.0,
    this.backhoeFrontSoilVolume = 0.0,
    this.heavyHaulRampsDeployed = false,
    this.heavyHaulCargoLoaded = false,
    this.heavyHaulCargoSecured = false,
    this.craneOutriggersDeployed = false,
    this.craneBoomExtPercent = 0.0,
    this.craneCableLengthPx = 40.0,
    this.craneCargoId,
  });

  final double worldX;
  final double worldY;
  final double velocityX;
  final double bucketTipX;
  final double bucketTipY;
  final double cameraX;
  final int activeSegmentCount;
  final int totalGeneratedSegments;
  final double terrainMinX;
  final double terrainMaxX;
  final double groundHeightAtExcavator;
  final bool isDiggingActive;
  final bool isDumpingActive;
  final bool isBucketDumpOriented;
  final int modifiedTerrainSamples;
  final double maxDigDepthPx;
  final double deformationRadiusPx;
  final double bucketSoilVolume;
  final double bucketCapacity;
  final double bucketFillPercentage;
  final double soilRemovedPerUpdate;
  final double soilDepositedPerUpdate;
  final double totalDepositedSoil;
  final int activeSoilPileCount;
  final ExcavatorRigPose pose;
  final String environmentType;
  final int renderedDecorations;
  final int decorationCullRefreshes;
  final String activeVehicleType;
  final double truckCargoVolume;
  final double truckCargoCapacity;
  final double truckBedAngleDeg;
  final double telehandlerBoomPitchDeg;
  final double telehandlerExtensionPercent;
  final double telehandlerForkTiltDeg;
  final String? telehandlerPayloadId;
  final bool backhoeStabilizersDeployed;
  final double backhoeRearSoilVolume;
  final double backhoeFrontSoilVolume;
  final bool heavyHaulRampsDeployed;
  final bool heavyHaulCargoLoaded;
  final bool heavyHaulCargoSecured;
  final bool craneOutriggersDeployed;
  final double craneBoomExtPercent;
  final double craneCableLengthPx;
  final String? craneCargoId;
}

/// Main game engine controller for Construction Simulator.
///
/// Manages engine lifecycle, responsive 2D side-view camera, world updates,
/// operator input state, real asset preloading, and operator/debug modes.
class ConstructionGame extends FlameGame<ConstructionWorld>
    with HasCollisionDetection, TapCallbacks {
  ConstructionGame({
    GameConfig? config,
    GameAssetRepository? assetRepository,
    ExcavatorOperatorInput? operatorInput,
    TerrainConfig terrainConfig = const TerrainConfig(),
    TerrainRegionArchiveBackend? terrainArchiveBackend,
    SoilStateArchiveBackend? soilStateArchiveBackend,
    WorldStateArchiveBackend? worldStateArchiveBackend,
    MissionArchiveBackend? missionArchiveBackend,
    CampaignArchiveBackend? campaignArchiveBackend,
    MissionConfig? missionConfig,
    CampaignConfig? campaignConfig,
    this.usePersistentArchive = true,
    this.autoPreload = true,
    this.deferSecondaryVehiclePreload = false,
    this.monetizationService,
  }) : config = config ?? const GameConfig(),
        assetRepository = assetRepository ?? GameAssetRepository(),
        operatorInput = operatorInput ?? ExcavatorOperatorInput(),
        audioController = GameAudioController(
          soundEnabled: (config ?? const GameConfig()).soundEnabled,
        ),
        super(
          world: ConstructionWorld(
            terrainConfig: terrainConfig,
            terrainArchiveBackend: terrainArchiveBackend,
            soilStateArchiveBackend: soilStateArchiveBackend,
            worldStateArchiveBackend: worldStateArchiveBackend,
            missionArchiveBackend: missionArchiveBackend,
            campaignArchiveBackend: campaignArchiveBackend,
            missionConfig: missionConfig,
            campaignConfig: campaignConfig,
          ),
          camera: GameCamera.create(),
        ) {
    configNotifier = ValueNotifier<GameConfig>(this.config);
    world.missionManager.uiNotifier.addListener(_onMissionUiChanged);
    world.campaignManager.uiNotifier.addListener(_onCampaignUiChanged);
    if (monetizationService != null) {
      world.campaignManager.interstitialStateProvider =
          () => monetizationService!.exportInterstitialState();
      world.campaignManager.onInterstitialStateRestored =
          (raw) => monetizationService!.restoreInterstitialState(raw);
      world.campaignManager.onEligibleMissionCompleted = (completionTxId) {
        monetizationService!.recordEligibleMissionCompleted(completionTxId);
      };
      monetizationService!.onInterstitialStateChanged = () {
        world.campaignManager.queueCampaignCheckpoint(force: true);
      };
    }
  }

  MissionManager get missionManager => world.missionManager;
  CampaignManager get campaignManager => world.campaignManager;
  GarageStateController get garageController => world.garageController;
  VehicleManager get vehicleManager => world.vehicleManager;
  ValueNotifier<MissionUiState> get missionUiNotifier =>
      world.missionManager.uiNotifier;
  ValueNotifier<CampaignUiState> get campaignUiNotifier =>
      world.campaignManager.uiNotifier;

  /// Effective logical width shown by the responsive viewport (>= 1280.0).
  double get currentLogicalViewportWidth =>
      math.max(GameConstants.logicalWidth, camera.viewport.virtualSize.x);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (world.isReady) {
      world.syncViewportSpan();
    }
  }

  final bool autoPreload;
  final bool deferSecondaryVehiclePreload;
  final bool usePersistentArchive;
  final MonetizationService? monetizationService;
  GameConfig config;
  final GameAssetRepository assetRepository;
  final ExcavatorOperatorInput operatorInput;
  final GameAudioController audioController;

  /// Future for background Environment V2.1 texture preloading (when autoPreload is true).
  Future<void>? environmentV21PreloadFuture;

  /// Notifier exposing smoothed real-time FPS to debug widgets.
  final ValueNotifier<double> fpsNotifier = ValueNotifier<double>(60.0);

  /// Throttled telemetry snapshot updated periodically (~10 Hz) to avoid UI thrashing.
  final ValueNotifier<ExcavatorTelemetry> telemetryNotifier =
      ValueNotifier<ExcavatorTelemetry>(const ExcavatorTelemetry());

  /// Real-time mini-map tracking snapshot updated from the game tick when position/heading changes.
  final ValueNotifier<MapTrackingState> mapTrackingNotifier =
      ValueNotifier<MapTrackingState>(const MapTrackingState());

  double _lastValidHeadingRadians = 0.0;
  VehicleType? _lastTrackedVehicleType;
  String? _lastTrackedMissionId;
  Object? _lastTrackedElevationProfile;
  int _lastTrackedTerrainSamples = -1;
  List<double> _cachedTerrainProfile = const <double>[];

  /// Notifier exposing the active configuration to overlay UI controls.
  late final ValueNotifier<GameConfig> configNotifier;

  /// Whether gameplay is currently paused via the in-game pause overlay.
  final ValueNotifier<bool> isPausedNotifier = ValueNotifier<bool>(false);

  /// Active safety interlock feedback message for the currently controlled vehicle.
  final ValueNotifier<String?> interlockWarningNotifier =
      ValueNotifier<String?>(null);

  /// Real asset/world readiness progress (`0.0..1.0`) when loading, or `null` when idle.
  final ValueNotifier<double?> loadingProgressNotifier = ValueNotifier<double?>(null);

  bool get isGameplayPaused => isPausedNotifier.value;

  void pauseGameplay() {
    if (isPausedNotifier.value) return;
    isPausedNotifier.value = true;
    releaseAllInputs();
    interlockWarningNotifier.value = null;
    audioController.playCue('pause');
    pauseEngine();
    if (overlays.registeredOverlays.contains(GameConstants.pauseOverlayKey)) {
      overlays.add(GameConstants.pauseOverlayKey);
    }
  }

  void resumeGameplay() {
    if (!isPausedNotifier.value) return;
    isPausedNotifier.value = false;
    audioController.playCue('resume');
    if (overlays.registeredOverlays.contains(GameConstants.pauseOverlayKey)) {
      overlays.remove(GameConstants.pauseOverlayKey);
    }
    resumeEngine();
  }

  int _frameCount = 0;
  double _timeAccumulator = 0.0;
  double _telemetryAccumulator = 0.0;
  double _archiveCheckpointAccumulator = 0.0;
  double _soilCheckpointAccumulator = 0.0;
  double _worldCheckpointAccumulator = 0.0;
  double _missionCheckpointAccumulator = 0.0;

  int _lastCompletedObjectivesCount = 0;
  MissionState? _lastMissionState;

  void _onMissionUiChanged() {
    final ui = world.missionManager.uiNotifier.value;
    final completedObjs = world.missionManager.mission.objectiveTracker
        .progressList
        .where((o) => o.isCompleted)
        .length;
    final state = ui.progress.state;
    if (((completedObjs > _lastCompletedObjectivesCount) ||
        (state == MissionState.completed &&
            _lastMissionState != MissionState.completed))) {
      audioController.playCue(
        state == MissionState.completed
            ? 'mission_completed'
            : 'objective_completed',
      );
    }
    _lastCompletedObjectivesCount = completedObjs;
    _lastMissionState = state;
    _syncMissionOverlays(ui);
  }

  void _onCampaignUiChanged() {
    _syncCampaignSelectionOverlay(world.campaignManager.uiNotifier.value);
  }

  @override
  Color backgroundColor() => GameConstants.skyColor;

  @override
  Future<void> onLoad() async {
    // Attach default local persistent terrain & soil state archives before world mounts
    if (usePersistentArchive &&
        autoPreload &&
        !world.hasCustomArchiveBackend) {
      final resolvedArchive = await resolveDefaultPersistentTerrainArchive();
      if (resolvedArchive != null) {
        world.attachArchiveBackend(resolvedArchive);
      }
    } else if (!world.deformationStore.archiveBackend.isInitialized) {
      await world.deformationStore.initializeArchive();
    }

    if (usePersistentArchive && !world.hasCustomSoilArchiveBackend) {
      final terrainBackend = world.deformationStore.archiveBackend;
      if (terrainBackend is LocalFileTerrainRegionArchive) {
        final pairedSoilArchive = LocalFileSoilStateArchive(
          directory: terrainBackend.directory,
        );
        await pairedSoilArchive.initialize();
        world.attachSoilArchiveBackend(pairedSoilArchive);
      } else if (autoPreload) {
        final resolvedSoilArchive =
            await resolveDefaultPersistentSoilStateArchive();
        if (resolvedSoilArchive != null) {
          world.attachSoilArchiveBackend(resolvedSoilArchive);
        }
      }
    } else if (!world.soilStateArchiveBackend.isInitialized) {
      await world.soilStateArchiveBackend.initialize();
    }

    if (usePersistentArchive && !world.hasCustomWorldArchiveBackend) {
      final terrainBackend = world.deformationStore.archiveBackend;
      if (terrainBackend is LocalFileTerrainRegionArchive) {
        final pairedWorldArchive = LocalFileWorldStateArchive(
          directory: terrainBackend.directory,
        );
        await pairedWorldArchive.initialize();
        world.attachWorldArchiveBackend(pairedWorldArchive);
      } else if (autoPreload) {
        final resolvedWorldArchive =
            await resolveDefaultPersistentWorldStateArchive();
        if (resolvedWorldArchive != null) {
          world.attachWorldArchiveBackend(resolvedWorldArchive);
        }
      }
    } else if (!world.worldStateArchiveBackend.isInitialized) {
      await world.worldStateArchiveBackend.initialize();
    }

    if (usePersistentArchive && !world.hasCustomMissionArchiveBackend) {
      final terrainBackend = world.deformationStore.archiveBackend;
      if (terrainBackend is LocalFileTerrainRegionArchive) {
        final pairedMissionArchive = LocalFileMissionArchive(
          directory: terrainBackend.directory,
        );
        await pairedMissionArchive.initialize();
        world.attachMissionArchiveBackend(pairedMissionArchive);
      } else if (autoPreload) {
        final resolvedMissionArchive =
            await resolveDefaultPersistentMissionArchive();
        if (resolvedMissionArchive != null) {
          world.attachMissionArchiveBackend(resolvedMissionArchive);
        }
      }
    } else if (!world.missionArchiveBackend.isInitialized) {
      await world.missionArchiveBackend.initialize();
    }

    if (usePersistentArchive && !world.hasCustomCampaignArchiveBackend) {
      final terrainBackend = world.deformationStore.archiveBackend;
      final missionBackend = world.missionArchiveBackend;
      if (terrainBackend is LocalFileTerrainRegionArchive) {
        final pairedCampaign = LocalFileCampaignArchive(
          directory: terrainBackend.directory,
        );
        await pairedCampaign.initialize();
        world.attachCampaignArchiveBackend(pairedCampaign);
      } else if (missionBackend is LocalFileMissionArchive) {
        final pairedCampaign = LocalFileCampaignArchive(
          directory: missionBackend.directory,
        );
        await pairedCampaign.initialize();
        world.attachCampaignArchiveBackend(pairedCampaign);
      } else if (autoPreload) {
        final resolvedCampaign =
            await resolveDefaultPersistentCampaignArchive();
        if (resolvedCampaign != null) {
          world.attachCampaignArchiveBackend(resolvedCampaign);
        }
      }
    } else if (!world.campaignArchiveBackend.isInitialized) {
      await world.campaignArchiveBackend.initialize();
    }

    // Preload curated active game assets once before world initialisation
    if (autoPreload) {
      final savedMissionId =
          world.campaignArchiveBackend.loadedSnapshot?.selectedMissionId ??
          world.missionArchiveBackend.loadedSnapshot?.missionId ??
          world.missionManager.config.missionId;
      final savedCfg = world.campaignManager.config.registry.findById(
        savedMissionId,
      );
      final neededAtStart = <VehicleType>{
        ...(savedCfg ?? world.missionManager.config).requiredSceneVehicles,
      };
      final rawSavedVehicle =
          world.soilStateArchiveBackend.loadedSnapshot?.activeVehicleType;
      if (rawSavedVehicle != null && rawSavedVehicle.isNotEmpty) {
        neededAtStart.add(VehicleManager.parseVehicleType(rawSavedVehicle));
      }
      final needsDumpTruckAtStart =
          !deferSecondaryVehiclePreload ||
          neededAtStart.contains(VehicleType.dumpTruck);
      final needsTelehandlerAtStart =
          !deferSecondaryVehiclePreload ||
          neededAtStart.contains(VehicleType.telehandler);
      final needsBackhoeAtStart = neededAtStart.contains(
        VehicleType.backhoeLoader,
      );
      final needsHeavyHaulAtStart =
          !deferSecondaryVehiclePreload ||
          neededAtStart.contains(VehicleType.heavyHaul);
      final needsMobileCraneAtStart = neededAtStart.contains(
        VehicleType.mobileCrane,
      );
      final needsCementMixerAtStart = neededAtStart.contains(
        VehicleType.cementMixer,
      );
      final excluded = <String>{
        if (!needsDumpTruckAtStart) ...GameAssetRepository.dumpTruckAssetIds,
        if (!needsTelehandlerAtStart)
          ...GameAssetRepository.telehandlerAssetIds,
        if (!needsBackhoeAtStart) ...GameAssetRepository.backhoeAssetIds,
        if (!needsHeavyHaulAtStart) ...GameAssetRepository.heavyHaulAssetIds,
        if (!needsCementMixerAtStart) ...[
          ...GameAssetRepository.cementMixerV12AssetIds,
          ...GameAssetRepository.cementMixerV2AssetIds,
        ] else
          ...GameAssetRepository.cementMixerV2AssetIds,
        if (!needsMobileCraneAtStart) ...[
          ...GameAssetRepository.mobileCraneAssetIds,
          ...GameAssetRepository.mobileCraneV611AssetIds,
          ...GameAssetRepository.mobileCraneV612AssetIds,
          ...GameAssetRepository.mobileCraneV613AssetIds,
          ...GameAssetRepository.mobileCraneV614AssetIds,
        ] else if (MobileCraneComponent.useV611Runtime) ...[
          ...GameAssetRepository.mobileCraneAssetIds,
          ...GameAssetRepository.mobileCraneV611AssetIds,
          ...GameAssetRepository.mobileCraneV612AssetIds,
          ...GameAssetRepository.mobileCraneV613AssetIds,
        ] else ...[
          ...GameAssetRepository.mobileCraneV611AssetIds,
          ...GameAssetRepository.mobileCraneV612AssetIds,
          ...GameAssetRepository.mobileCraneV613AssetIds,
          ...GameAssetRepository.mobileCraneV614AssetIds,
        ],
      };
      await assetRepository.preloadAssets(
        images,
        excludeAssetIds: excluded.isEmpty ? null : excluded,
      );
    }

    await super.onLoad();

    if (autoPreload) {
      // Load heavy 3840x1080 & 2720x1530 Environment V2.1 textures asynchronously
      // into the dedicated environment image cache without blocking startup.
      environmentV21PreloadFuture = assetRepository
          .preloadEnvironmentV21CoreAssets(assetRepository.environmentImages)
          .then((_) {
            if (world.isReady) {
              world.refreshEnvironmentV21Textures();
            }
          });
    }

    camera.world = world;
    camera.viewfinder.zoom = 1.0;

    if (config.showComponentBounds) {
      debugMode = true;
    }
    _syncOverlayVisibility(config);
  }

  /// Updates game configuration at runtime (e.g. toggling pivots, debug mode, or camera follow).
  void updateConfig(GameConfig newConfig) {
    config = newConfig;
    audioController.setSoundEnabled(newConfig.soundEnabled);
    configNotifier.value = newConfig;
    debugMode = newConfig.showComponentBounds;
    if (!newConfig.developerDebugMode && world.isReady) {
      world.syncVehicleForActiveMission();
    }
    _syncOverlayVisibility(newConfig);
    world.applyConfig();
  }

  void _syncOverlayVisibility(GameConfig cfg) {
    final registered = overlays.registeredOverlays;
    if (registered.contains(GameConstants.debugOverlayKey)) {
      if (cfg.showDebugOverlay) {
        overlays.add(GameConstants.debugOverlayKey);
      } else {
        overlays.remove(GameConstants.debugOverlayKey);
      }
    }
    if (registered.contains(GameConstants.operatorOverlayKey)) {
      if (cfg.showOperatorControls) {
        overlays.add(GameConstants.operatorOverlayKey);
      } else {
        overlays.remove(GameConstants.operatorOverlayKey);
      }
    }
    _syncMissionOverlays(world.missionManager.uiNotifier.value);
    _syncCampaignSelectionOverlay(world.campaignManager.uiNotifier.value);
  }

  void _syncCampaignSelectionOverlay(CampaignUiState ui) {
    final registered = overlays.registeredOverlays;
    if (registered.contains(GameConstants.missionSelectionOverlayKey)) {
      if (ui.isSelectionVisible) {
        overlays.add(GameConstants.missionSelectionOverlayKey);
      } else {
        overlays.remove(GameConstants.missionSelectionOverlayKey);
        if (world.isReady && !config.developerDebugMode) {
          world.syncVehicleForActiveMission();
        }
      }
    }
  }

  void _syncMissionOverlays(MissionUiState ui) {
    final registered = overlays.registeredOverlays;
    if (registered.contains(GameConstants.missionHudOverlayKey)) {
      if (config.showOperatorControls) {
        overlays.add(GameConstants.missionHudOverlayKey);
      } else {
        overlays.remove(GameConstants.missionHudOverlayKey);
      }
    }
    if (registered.contains(GameConstants.missionBriefingOverlayKey)) {
      if (ui.isBriefingVisible) {
        overlays.add(GameConstants.missionBriefingOverlayKey);
      } else {
        overlays.remove(GameConstants.missionBriefingOverlayKey);
      }
    }
    if (registered.contains(GameConstants.missionCompletedOverlayKey)) {
      if (ui.isCompletionModalVisible) {
        overlays.add(GameConstants.missionCompletedOverlayKey);
      } else {
        overlays.remove(GameConstants.missionCompletedOverlayKey);
      }
    }
  }

  /// Switches between clean gameplay Operator Mode and Developer Debug Mode.
  void toggleDeveloperMode() {
    final nextDev = !config.developerDebugMode;
    updateConfig(
      config.copyWith(
        developerDebugMode: nextDev,
        showDebugOverlay: nextDev,
        showDebugPivots: nextDev ? config.showDebugPivots : false,
        showHydraulicMarkers: nextDev ? config.showHydraulicMarkers : false,
        showBucketTipMarker: nextDev ? config.showBucketTipMarker : false,
        showBucketCollisionBounds:
            nextDev ? config.showBucketCollisionBounds : false,
        showReachEnvelope: nextDev ? config.showReachEnvelope : false,
        showTerrainDebug: nextDev ? config.showTerrainDebug : false,
        showDiggingDebug: nextDev ? config.showDiggingDebug : false,
        showSoilDebug: nextDev ? config.showSoilDebug : false,
        showRiggingDebugInfo: nextDev ? config.showRiggingDebugInfo : false,
        showComponentBounds: nextDev ? config.showComponentBounds : false,
      ),
    );
  }

  /// Sets a continuous hold control state safely and checkpoints on release.
  void setOperatorControl(OperatorControlAction action, bool pressed) {
    final releasingDigOrDump = (action == OperatorControlAction.dig &&
            operatorInput.dig &&
            !pressed) ||
        (action == OperatorControlAction.dump && operatorInput.dump && !pressed);
    final releasingDrive = (action == OperatorControlAction.moveForward &&
            operatorInput.moveForward &&
            !pressed) ||
        (action == OperatorControlAction.moveReverse &&
            operatorInput.moveReverse &&
            !pressed);

    operatorInput.setAction(action, pressed);

    if (!world.isReady || world.isWorldResetInProgress) return;
    if (releasingDigOrDump) {
      if (action == OperatorControlAction.dig &&
          world.deformationStore.dirtyHotRegionCount > 0) {
        world.deformationStore.checkpointDirtyHotRegions();
      }
      if (world.isSoilStateDirty) {
        world.queueSoilStateCheckpoint();
      }
      if (world.missionManager.isDirty) {
        world.queueMissionStateCheckpoint();
      }
    }
    if (releasingDrive && world.isWorldStateDirty) {
      world.queueWorldStateCheckpoint();
    }
  }

  /// Clears all held inputs immediately (called on pointer cancel or app pause).
  void releaseAllInputs() {
    operatorInput.resetAll();
    if (world.isReady) {
      world.vehicleManager.releaseAllInputs();
    }
    interlockWarningNotifier.value = null;
  }

  /// Called by ExcavatorComponent when continuous operator controls mutate pose angles.
  void syncPoseFromExcavator(ExcavatorRigPose updatedPose) {
    config = config.copyWith(rigPose: updatedPose);
  }

  /// Updates only the modular rig pose angles without rebuilding world components.
  void updateRigPose(ExcavatorRigPose newPose) {
    final clamped = newPose.clamped();
    config = config.copyWith(rigPose: clamped);
    configNotifier.value = config;
    if (world.isReady) {
      world.excavator.updatePose(clamped);
    }
  }

  /// Resets the modular rig pose back to its default parked angles (arm only).
  void resetRigPose() {
    updateRigPose(const ExcavatorRigPose.defaultPose());
    _publishTelemetry();
  }

  /// Performs a contextual interaction (pickup material, deliver material, clear debris, prepare roadbed, place precision item).
  bool performContextualInteraction() {
    if (!world.isReady || world.isWorldResetInProgress) return false;
    final success = world.performContextualInteraction();
    if (success) {
      if (world.missionManager.isDirty) {
        world.queueMissionStateCheckpoint();
      }
      _publishTelemetry();
    }
    return success;
  }

  /// Executes the safe generational RESET WORLD transaction across position, camera,
  /// terrain archive, bucket inventory, and deposited soil piles.
  Future<bool> resetWorldSafely() async {
    interlockWarningNotifier.value = null;
    final ok = await world.resetWorldSafely();
    if (ok) {
      config = config.copyWith(rigPose: const ExcavatorRigPose.defaultPose());
      configNotifier.value = config;
      _publishTelemetry();
    }
    return ok;
  }

  double _cameraJitterTimer = 0.0;

  void triggerCameraImpactJitter() {
    _cameraJitterTimer = 0.15;
  }

  @override
  void update(double dt) {
    if (isPausedNotifier.value) {
      interlockWarningNotifier.value = null;
      return;
    }
    super.update(dt);
    _syncInterlockWarning();
    _publishMapTracking();

    if (_cameraJitterTimer > 0.0) {
      _cameraJitterTimer = math.max(0.0, _cameraJitterTimer - dt);
      final jitterX = math.sin(_cameraJitterTimer * 50.0) * 1.8;
      final jitterY = math.cos(_cameraJitterTimer * 50.0) * 1.2;
      camera.viewfinder.position += Vector2(jitterX, jitterY);
    }

    // Compute FPS metrics periodically (every 0.25s) to avoid UI thrashing
    _frameCount++;
    _timeAccumulator += dt;
    if (_timeAccumulator >= 0.25) {
      final currentFps = _frameCount / _timeAccumulator;
      fpsNotifier.value = currentFps;
      _frameCount = 0;
      _timeAccumulator = 0.0;
    }

    _telemetryAccumulator += dt;
    if (_telemetryAccumulator >= 0.1) {
      _telemetryAccumulator = 0.0;
      _publishTelemetry();
    }

    // Non-blocking batched checkpointing for terrain and soil state
    if (world.isReady && world.deformationStore.dirtyHotRegionCount > 0) {
      _archiveCheckpointAccumulator += dt;
      final threshold = operatorInput.dig ? 2.0 : 0.4;
      if (_archiveCheckpointAccumulator >= threshold) {
        _archiveCheckpointAccumulator = 0.0;
        world.deformationStore.checkpointDirtyHotRegions();
      }
    } else {
      _archiveCheckpointAccumulator = 0.0;
    }

    if (world.isReady && !world.isWorldResetInProgress && world.isSoilStateDirty) {
      _soilCheckpointAccumulator += dt;
      final threshold = (operatorInput.dig || operatorInput.dump) ? 1.5 : 0.4;
      if (_soilCheckpointAccumulator >= threshold) {
        _soilCheckpointAccumulator = 0.0;
        world.queueSoilStateCheckpoint();
      }
    } else {
      _soilCheckpointAccumulator = 0.0;
    }

    if (world.isReady && !world.isWorldResetInProgress && world.isWorldStateDirty) {
      _worldCheckpointAccumulator += dt;
      final isDriving = operatorInput.moveForward || operatorInput.moveReverse;
      final threshold = isDriving ? 1.5 : 0.4;
      if (_worldCheckpointAccumulator >= threshold) {
        _worldCheckpointAccumulator = 0.0;
        world.queueWorldStateCheckpoint();
      }
    } else {
      _worldCheckpointAccumulator = 0.0;
    }

    if (world.isReady &&
        !world.isWorldResetInProgress &&
        (world.campaignManager.isDirty || world.missionManager.isDirty)) {
      _missionCheckpointAccumulator += dt;
      final threshold = (operatorInput.dig || operatorInput.dump) ? 1.5 : 0.4;
      if (_missionCheckpointAccumulator >= threshold) {
        _missionCheckpointAccumulator = 0.0;
        world.queueMissionStateCheckpoint();
      }
    } else {
      _missionCheckpointAccumulator = 0.0;
    }
  }

  /// Checkpoints modified terrain & soil state and awaits serialized atomic disk flushes.
  Future<void> saveAndFlushTerrainArchive() =>
      world.flushPersistentState(checkpointDirty: true);

  /// Alias flushing all persistent terrain deformation, bucket load, and soil deposits.
  Future<void> saveAndFlushAllState() =>
      world.flushPersistentState(checkpointDirty: true);

  void _publishMapTracking() {
    if (_disposed || !world.isReady) return;
    final vm = world.vehicleManager;
    final activeType = vm.activeVehicleType;
    final cfg = world.missionManager.config;
    if (_lastTrackedVehicleType != activeType) {
      _lastTrackedVehicleType = activeType;
      _lastValidHeadingRadians = 0.0;
    }
    final modifiedCount = world.terrain.deformationStore.modifiedSampleCount;
    final elevationProfile = world.terrain.config.elevationProfile;
    if (_lastTrackedMissionId != cfg.missionId ||
        _lastTrackedElevationProfile != elevationProfile ||
        _lastTrackedTerrainSamples != modifiedCount) {
      _lastTrackedMissionId = cfg.missionId;
      _lastTrackedElevationProfile = elevationProfile;
      _lastTrackedTerrainSamples = modifiedCount;
      _cachedTerrainProfile = _sampleMissionTerrainProfile(cfg);
    }
    final vx = vm.activeVehicleVelocityX;
    if (vx > 2.0) {
      _lastValidHeadingRadians = 0.0;
    } else if (vx < -2.0) {
      _lastValidHeadingRadians = math.pi;
    }
    final pos = vm.activeVehicleComponent.position;
    final next = MapTrackingState(
      vehicleType: activeType,
      worldX: pos.x,
      worldY: pos.y,
      velocityX: vx,
      headingRadians: _lastValidHeadingRadians,
      terrainProfileOffsets: _cachedTerrainProfile,
      modifiedTerrainSamples: modifiedCount,
    );
    if (mapTrackingNotifier.value != next) {
      mapTrackingNotifier.value = next;
    }
  }

  List<double> _sampleMissionTerrainProfile(MissionConfig cfg) {
    const sampleCount = 48;
    final minWorld = math.min(
      -200.0,
      math.min(cfg.excavationZone.minX, cfg.disposalZone.minX) - 250.0,
    );
    final maxWorld = math.max(
      2400.0,
      math.max(cfg.excavationZone.maxX, cfg.disposalZone.maxX) + 250.0,
    );
    final span = math.max(1.0, maxWorld - minWorld);
    final baseY = world.terrain.config.baseGroundY;
    return List<double>.unmodifiable(
      List<double>.generate(sampleCount, (i) {
        final wx = minWorld + (i / (sampleCount - 1)) * span;
        return world.terrain.getGroundHeightAt(wx) - baseY;
      }),
    );
  }

  void _publishTelemetry() {
    if (_disposed || !world.isReady) return;
    _publishMapTracking();
    final ex = world.excavator;
    final tip = ex.computeBucketTipWorld();
    final t = world.terrain;
    telemetryNotifier.value = ExcavatorTelemetry(
      worldX: world.vehicleManager.activeVehicleWorldX,
      worldY: world.vehicleManager.activeVehicleComponent.position.y,
      velocityX: world.vehicleManager.activeVehicleVelocityX,
      bucketTipX: tip.x,
      bucketTipY: tip.y,
      cameraX: camera.viewfinder.position.x,
      activeSegmentCount: t.activeSegmentCount,
      totalGeneratedSegments: t.totalGeneratedCount,
      terrainMinX: t.retainedMinX,
      terrainMaxX: t.retainedMaxX,
      groundHeightAtExcavator: t.getGroundHeightAt(ex.position.x),
      isDiggingActive: operatorInput.dig,
      isDumpingActive: operatorInput.dump,
      isBucketDumpOriented: ex.isBucketOrientedForDumping,
      modifiedTerrainSamples: t.deformationStore.modifiedSampleCount,
      maxDigDepthPx: t.deformationStore.maxRecordedDepth,
      deformationRadiusPx: t.config.deformationRadius,
      bucketSoilVolume: ex.bucketSoil.currentVolume,
      bucketCapacity: ex.bucketSoil.maxCapacity,
      bucketFillPercentage: ex.bucketSoil.fillPercentage,
      soilRemovedPerUpdate: world.lastRemovedVolumePerUpdate,
      soilDepositedPerUpdate: world.lastDepositedVolumePerUpdate,
      totalDepositedSoil: world.soilDepositStore.totalDepositedVolume,
      activeSoilPileCount: world.soilDepositStore.activePileCount,
      pose: ex.rigPose,
      environmentType: world.activeEnvironmentType.name,
      renderedDecorations: world.renderedDecorationCount,
      decorationCullRefreshes: world.decorationCullRefreshCount,
      activeVehicleType: world.vehicleManager.activeVehicleType.name,
      truckCargoVolume: world.dumpTruck.cargoVolume,
      truckCargoCapacity: world.dumpTruck.maxCargoCapacity,
      truckBedAngleDeg: world.dumpTruck.bedAngleDegrees,
      telehandlerBoomPitchDeg: world.telehandler.boomPitchDegrees,
      telehandlerExtensionPercent: world.telehandler.boomExtensionRatio * 100.0,
      telehandlerForkTiltDeg: world.telehandler.forkTiltDegrees,
      telehandlerPayloadId: world.telehandler.carriedPayload?.id,
      backhoeStabilizersDeployed: world.backhoeLoader.isStabilizerDeployed,
      backhoeRearSoilVolume: world.backhoeLoader.rearSoilVolume,
      backhoeFrontSoilVolume: world.backhoeLoader.frontSoilVolume,
      heavyHaulRampsDeployed: world.heavyHaul.isRampFullyDeployed,
      heavyHaulCargoLoaded: world.heavyHaul.isCargoLoaded,
      heavyHaulCargoSecured: world.heavyHaul.isCargoSecured,
      craneOutriggersDeployed: world.mobileCrane.isOutriggerDeployed,
      craneBoomExtPercent: world.mobileCrane.boomExtensionRatio * 100.0,
      craneCableLengthPx: world.mobileCrane.cableLengthPx,
      craneCargoId: world.mobileCrane.suspendedCargo?.id,
    );
  }

  bool _disposed = false;

  @override
  void onDispose() {
    releaseAllInputs();
    unawaited(world.flushPersistentState(checkpointDirty: true));
    super.onDispose();
  }

  /// Disposes long-lived notifiers and managers when the host app terminates.
  void _syncInterlockWarning() {
    if (!world.isReady || world.isWorldResetInProgress) {
      interlockWarningNotifier.value = null;
      return;
    }
    final active = world.vehicleManager.activeVehicleComponent;
    String? warning;
    if (active is DumpTruckComponent) {
      warning = active.activeInterlockWarning;
    } else if (active is TelehandlerComponent) {
      warning = active.activeInterlockWarning;
    } else if (active is MobileCraneComponent) {
      warning = active.activeInterlockWarning;
    } else if (active is HeavyHaulComponent) {
      warning = active.activeInterlockWarning;
    }
    interlockWarningNotifier.value = warning;
  }

  void disposeSession() {
    if (_disposed) return;
    _disposed = true;
    world.missionManager.uiNotifier.removeListener(_onMissionUiChanged);
    world.campaignManager.uiNotifier.removeListener(_onCampaignUiChanged);
    releaseAllInputs();
    unawaited(world.flushPersistentState(checkpointDirty: true));
    fpsNotifier.dispose();
    telemetryNotifier.dispose();
    mapTrackingNotifier.dispose();
    configNotifier.dispose();
    isPausedNotifier.dispose();
    interlockWarningNotifier.dispose();
    loadingProgressNotifier.dispose();
    world.campaignManager.dispose();
    world.missionManager.dispose();
    world.garageController.dispose();
    if (world.isReady) {
      world.vehicleManager.dispose();
    }
  }
}
