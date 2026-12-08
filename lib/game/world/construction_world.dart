import 'dart:math' as math;
import 'package:flame/components.dart';
import '../../core/constants/game_constants.dart';
import '../../data/models/excavator_component_metadata.dart';
import '../../data/repositories/game_asset_repository.dart';
import '../components/environment/construction_backdrop.dart';
import '../components/environment/ground_component.dart';
import '../components/excavator/excavator_bucket_soil.dart';
import '../components/excavator/excavator_component.dart';
import '../components/excavator/excavator_pivot_config.dart';
import '../construction_game.dart';
import 'terrain/soil_deposit.dart';
import 'terrain/terrain_component.dart';
import 'terrain/terrain_config.dart';
import 'terrain/terrain_deformation_store.dart';
import 'terrain/terrain_region_archive.dart';

/// Immutable mass-conservation snapshot across terrain, bucket, and soil deposits.
class SoilAccountingSnapshot {
  const SoilAccountingSnapshot({
    required this.totalExcavatedFromTerrain,
    required this.bucketStoredVolume,
    required this.bucketRemainingCapacity,
    required this.totalDepositedVolume,
    required this.totalCollectedDuringSession,
    required this.totalDumpedDuringSession,
  });

  final double totalExcavatedFromTerrain;
  final double bucketStoredVolume;
  final double bucketRemainingCapacity;
  final double totalDepositedVolume;
  final double totalCollectedDuringSession;
  final double totalDumpedDuringSession;

  double get accountedOutputVolume =>
      bucketStoredVolume + totalDepositedVolume;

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
  })  : _terrainConfig = terrainConfig,
        _hasCustomArchiveBackend = terrainArchiveBackend != null {
    _deformationStore = TerrainDeformationStore(
      sampleSpacing: terrainConfig.sampleSpacing,
      maxDigDepth: terrainConfig.maxDigDepth,
      maxStoredSamples: terrainConfig.maxStoredDeformationSamples,
      archiveBackend: terrainArchiveBackend,
    );
  }

  final TerrainConfig _terrainConfig;
  late TerrainDeformationStore _deformationStore;
  bool _hasCustomArchiveBackend;
  final SoilDepositStore _soilDepositStore = SoilDepositStore();
  ExcavatorBucketSoil? _bucketSoil;

  bool get hasCustomArchiveBackend => _hasCustomArchiveBackend;
  TerrainDeformationStore get deformationStore => _deformationStore;
  SoilDepositStore get soilDepositStore => _soilDepositStore;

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

  late ConstructionBackdrop backdrop;
  late GroundComponent ground;
  late TerrainComponent terrain;
  late SoilDepositComponent soilDeposits;
  late ExcavatorComponent excavator;

  double lastRemovedVolumePerUpdate = 0.0;
  double lastDepositedVolumePerUpdate = 0.0;
  double _totalCollectedDuringSession = 0.0;
  double _totalDumpedDuringSession = 0.0;

  double get totalCollectedDuringSession => _totalCollectedDuringSession;
  double get totalDumpedDuringSession => _totalDumpedDuringSession;

  /// Returns complete cross-system soil conservation metrics across terrain, bucket, and deposits.
  SoilAccountingSnapshot getSoilAccounting() {
    final stored = _bucketSoil?.currentVolume ?? 0.0;
    final remaining = _bucketSoil?.remainingCapacity ?? 0.0;
    return SoilAccountingSnapshot(
      totalExcavatedFromTerrain: _deformationStore.totalExcavatedVolume,
      bucketStoredVolume: stored,
      bucketRemainingCapacity: remaining,
      totalDepositedVolume: _soilDepositStore.totalDepositedVolume,
      totalCollectedDuringSession: _totalCollectedDuringSession,
      totalDumpedDuringSession: _totalDumpedDuringSession,
    );
  }

  bool _initialized = false;
  ExcavatorComponentsManifest? _manifest;

  bool get isReady => _initialized;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    if (!_deformationStore.archiveBackend.isInitialized) {
      await _deformationStore.initializeArchive();
    }

    if (game.autoPreload) {
      _manifest = await game.assetRepository.loadComponentManifest();
    } else {
      _manifest = game.assetRepository.cachedComponentManifest;
    }

    final scene = _resolveCachedSprites();
    final hasPanoramicBackdrop = scene.backdropSprite != null;

    backdrop = ConstructionBackdrop(
      backdropSprite: scene.backdropSprite,
      isFullPanoramicScene: hasPanoramicBackdrop,
    );
    await add(backdrop);

    terrain = TerrainComponent(
      config: _terrainConfig,
      deformationStore: _deformationStore,
      showSegmentDebug: game.config.showTerrainDebug,
      showDiggingDebug: game.config.showDiggingDebug,
    );
    terrain.updateTerrainForViewport(
      cameraCenterX: game.camera.viewfinder.position.x,
      viewportWidth: GameConstants.logicalWidth,
      excavatorX: GameConstants.defaultExcavatorX,
      force: true,
    );
    await add(terrain);

    // Preserve GroundComponent as lightweight ground-line overlay above terrain strata
    ground = GroundComponent(
      backdropProvidesGround: true,
      showGroundContactLine: game.config.showGroundContact,
      priority: 2,
    );
    await add(ground);

    soilDeposits = SoilDepositComponent(
      store: _soilDepositStore,
      showDebug: game.config.showSoilDebug,
      priority: 3,
    );
    soilDeposits.updateCameraSpan(
      game.camera.viewfinder.position.x,
      GameConstants.logicalWidth,
    );
    await add(soilDeposits);

    _bucketSoil ??= ExcavatorBucketSoil(
      maxCapacity: game.config.bucketCapacity,
    );
    excavator = _buildExcavator(scene, initialX: GameConstants.defaultExcavatorX);
    await add(excavator);
    _initialized = true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isReady) return;

    final safeDt = dt.clamp(0.0, 0.1);
    if (safeDt <= 0.0) return;

    final targetCamX = game.config.cameraFollowEnabled
        ? excavator.position.x
            .clamp(GameConstants.cameraMinX, GameConstants.cameraMaxX)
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

    // Update continuous horizon and camera-aware terrain segments in world space.
    backdrop.updateCameraSpan(resolvedCamX, GameConstants.logicalWidth);
    terrain.updateTerrainForViewport(
      cameraCenterX: resolvedCamX,
      viewportWidth: GameConstants.logicalWidth,
      excavatorX: excavator.position.x,
    );
    soilDeposits.updateCameraSpan(resolvedCamX, GameConstants.logicalWidth);

    lastRemovedVolumePerUpdate = 0.0;
    lastDepositedVolumePerUpdate = 0.0;

    // Apply bucket terrain digging only when DIG is held AND remaining bucket capacity > 0.
    // Soil removal is constrained to remainingCapacity BEFORE deformation so zero soil is lost.
    bool dugThisStep = false;
    if (game.operatorInput.dig && !excavator.bucketSoil.isFull) {
      final remainingCap = excavator.bucketSoil.remainingCapacity;
      final digResult = terrain.digWithBucket(
        bucketTipWorld: excavator.computeBucketTipWorld(),
        bucketCollisionBoundsWorld: excavator.computeBucketCollisionBoundsWorld(),
        dt: safeDt,
        maxVolumeToRemove: remainingCap,
      );
      if (digResult.validDig && digResult.removedVolume > 0.0) {
        dugThisStep = true;
        lastRemovedVolumePerUpdate = digResult.removedVolume;
        final collected = excavator.bucketSoil.collect(digResult.removedVolume);
        _totalCollectedDuringSession += collected;
      }
    }

    // Dump carried soil only when DUMP is actively held, bucket is oriented downward,
    // and discharge mouth is above solid terrain.
    if (game.operatorInput.dump && !dugThisStep) {
      lastDepositedVolumePerUpdate = _tryDumpBucketSoil(safeDt);
      _totalDumpedDuringSession += lastDepositedVolumePerUpdate;
    }

    // Keep excavator tracks supported along continuous road grade.
    final terrainY = terrain.getTrackSupportHeightAt(excavator.position.x);
    if (excavator.groundY != terrainY) {
      excavator.groundY = terrainY;
      excavator.position.y = terrainY;
    }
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
    );
    updatedTerrain.updateTerrainForViewport(
      cameraCenterX: game.camera.viewfinder.position.x,
      viewportWidth: GameConstants.logicalWidth,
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
      GameConstants.logicalWidth,
    );
    add(soilDeposits);

    _bucketSoil?.setCapacity(game.config.bucketCapacity);
    excavator.removeFromParent();
    excavator = _buildExcavator(scene, initialX: preservedX);
    add(excavator);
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

    final terrainSurfaceAtDischarge =
        terrain.getGroundHeightAt(dischargeWorld.x);
    final tipWorld = excavator.computeBucketTipWorld();
    final terrainSurfaceAtTip = terrain.getGroundHeightAt(tipWorld.x);

    // Prevent dumping through solid terrain or while bucket mouth is underground.
    if (dischargeWorld.y >= terrainSurfaceAtDischarge - 1.0 ||
        tipWorld.y > terrainSurfaceAtTip + 8.0) {
      return 0.0;
    }

    final safeDumpDt = dt.clamp(0.0, 0.05);
    final requested = math.min(
      excavator.bucketSoil.currentVolume,
      game.config.bucketDumpRate * safeDumpDt,
    );
    final removed = excavator.bucketSoil.remove(requested);
    if (removed <= 0.0) return 0.0;

    _soilDepositStore.addDeposit(
      worldX: dischargeWorld.x,
      baseGroundY: terrainSurfaceAtDischarge,
      volume: removed,
      category: excavator.bucketSoil.category,
    );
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
      useModularPartsOnly: game.config.forceModularView &&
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
