import 'dart:async';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../core/config/game_config.dart';
import '../core/constants/game_constants.dart';
import '../data/repositories/game_asset_repository.dart';
import '../systems/input/excavator_operator_input.dart';
import 'camera/game_camera.dart';
import 'components/excavator/excavator_rig_pose.dart';
import 'world/construction_world.dart';
import 'world/terrain/terrain_config.dart';
import 'world/terrain/terrain_region_archive.dart';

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
    this.deformationRadiusPx = 38.0,
    this.bucketSoilVolume = 0.0,
    this.bucketCapacity = GameConstants.defaultBucketCapacity,
    this.bucketFillPercentage = 0.0,
    this.soilRemovedPerUpdate = 0.0,
    this.soilDepositedPerUpdate = 0.0,
    this.totalDepositedSoil = 0.0,
    this.activeSoilPileCount = 0,
    this.pose = const ExcavatorRigPose.defaultPose(),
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
    this.usePersistentArchive = true,
    this.autoPreload = true,
  })  : config = config ?? const GameConfig(),
        assetRepository = assetRepository ?? GameAssetRepository(),
        operatorInput = operatorInput ?? ExcavatorOperatorInput(),
        super(
          world: ConstructionWorld(
            terrainConfig: terrainConfig,
            terrainArchiveBackend: terrainArchiveBackend,
          ),
          camera: GameCamera.create(),
        ) {
    configNotifier = ValueNotifier<GameConfig>(this.config);
  }

  final bool autoPreload;
  final bool usePersistentArchive;
  GameConfig config;
  final GameAssetRepository assetRepository;
  final ExcavatorOperatorInput operatorInput;

  /// Notifier exposing smoothed real-time FPS to debug widgets.
  final ValueNotifier<double> fpsNotifier = ValueNotifier<double>(60.0);

  /// Throttled telemetry snapshot updated periodically (~10 Hz) to avoid UI thrashing.
  final ValueNotifier<ExcavatorTelemetry> telemetryNotifier =
      ValueNotifier<ExcavatorTelemetry>(const ExcavatorTelemetry());

  /// Notifier exposing the active configuration to overlay UI controls.
  late final ValueNotifier<GameConfig> configNotifier;

  int _frameCount = 0;
  double _timeAccumulator = 0.0;
  double _telemetryAccumulator = 0.0;
  double _archiveCheckpointAccumulator = 0.0;

  @override
  Color backgroundColor() => GameConstants.skyColor;

  @override
  Future<void> onLoad() async {
    // Attach default local persistent terrain archive before world mounts initial segments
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

    // Preload curated active game assets once before world initialisation
    if (autoPreload) {
      await assetRepository.preloadAssets(images);
    }

    await super.onLoad();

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
    configNotifier.value = newConfig;
    debugMode = newConfig.showComponentBounds;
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

  /// Sets a continuous hold control state safely.
  void setOperatorControl(OperatorControlAction action, bool pressed) {
    operatorInput.setAction(action, pressed);
  }

  /// Clears all held inputs immediately (called on pointer cancel or app pause).
  void releaseAllInputs() {
    operatorInput.resetAll();
    if (world.isReady) {
      world.excavator.stopMovementAndClearInput();
    }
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

  /// Resets the modular rig pose back to its default parked angles.
  void resetRigPose() {
    updateRigPose(const ExcavatorRigPose.defaultPose());
    _publishTelemetry();
  }

  @override
  void update(double dt) {
    super.update(dt);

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

    // Periodically queue dirty hot region checkpoints asynchronously without blocking update()
    _archiveCheckpointAccumulator += dt;
    if (_archiveCheckpointAccumulator >= 5.0) {
      _archiveCheckpointAccumulator = 0.0;
      if (world.isReady && world.deformationStore.dirtyHotRegionCount > 0) {
        world.deformationStore.checkpointDirtyHotRegions();
      }
    }
  }

  /// Checkpoints any modified hot regions and awaits serialized archive disk flush.
  Future<void> saveAndFlushTerrainArchive() async {
    await world.deformationStore.flushPendingArchiveWrites(checkpointHot: true);
  }

  void _publishTelemetry() {
    if (!world.isReady) return;
    final ex = world.excavator;
    final tip = ex.computeBucketTipWorld();
    final t = world.terrain;
    telemetryNotifier.value = ExcavatorTelemetry(
      worldX: ex.position.x,
      worldY: ex.position.y,
      velocityX: ex.currentVelocityX,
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
    );
  }

  bool _disposed = false;

  @override
  void onDispose() {
    if (_disposed) return;
    _disposed = true;
    releaseAllInputs();
    unawaited(world.deformationStore.flushPendingArchiveWrites(checkpointHot: true));
    fpsNotifier.dispose();
    telemetryNotifier.dispose();
    configNotifier.dispose();
    super.onDispose();
  }
}
