import 'dart:async';
import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import 'terrain_config.dart';
import 'terrain_deformation_store.dart';
import 'terrain_generator.dart';
import 'terrain_segment.dart';

/// Result returned when applying bucket excavation to terrain.
///
/// Volume accounting approximation:
/// Computes 2D side-view cross-sectional area (`world px^2`, equivalent to unit
/// out-of-plane bucket width = 1.0 world unit) from exact per-sample depth
/// changes: `sum((newDepthDelta - prevDepthDelta) * sampleSpacing)`.
/// Limitations: assumes unit bucket width and piecewise-linear surface changes
/// at [TerrainConfig.sampleSpacing] intervals; slope relaxation increases are
/// included once without double-counting.
class TerrainDigResult {
  const TerrainDigResult({
    this.validDig = false,
    this.removedVolume = 0.0,
    this.modifiedSampleCount = 0,
    this.digPosition,
    this.invalidatedSegmentCount = 0,
  });

  final bool validDig;
  final double removedVolume;
  final int modifiedSampleCount;
  final Vector2? digPosition;
  final int invalidatedSegmentCount;

  /// Legacy alias preserved for Stage 15.2 callers.
  bool get didDeform => validDig;

  /// Legacy alias preserved for Stage 15.2 callers.
  int get modifiedSamples => modifiedSampleCount;
}

/// World-space infinite side-view terrain owner, renderer, and deformation surface.
///
/// Generates and caches deterministic horizontal [TerrainSegment]s backed by a shared
/// world-space [TerrainDeformationStore] so excavated trenches persist cleanly across
/// segment eviction/regeneration and invalidate only affected segment caches.
class TerrainComponent extends PositionComponent {
  TerrainComponent({
    this.config = const TerrainConfig(),
    TerrainDeformationStore? deformationStore,
    this.showSegmentDebug = false,
    this.showDiggingDebug = false,
    super.priority = 1,
  })  : generator = TerrainGenerator(config: config),
        deformationStore = deformationStore ??
            TerrainDeformationStore(
              sampleSpacing: config.sampleSpacing,
              maxDigDepth: config.maxDigDepth,
              maxStoredSamples: config.maxStoredDeformationSamples,
            ),
        super(position: Vector2.zero());

  final TerrainConfig config;
  final TerrainGenerator generator;
  final TerrainDeformationStore deformationStore;
  final bool showSegmentDebug;
  final bool showDiggingDebug;

  final Map<int, TerrainSegment> _segments = <int, TerrainSegment>{};
  final Set<int> _modifiedSampleScratch = <int>{};
  int _totalGeneratedCount = 0;
  int _totalEvictedCount = 0;
  int _totalInvalidations = 0;
  double _lastCamCenterX = double.nan;
  double _lastExcavatorX = double.nan;

  Map<int, TerrainSegment> get segments => Map.unmodifiable(_segments);
  int get activeSegmentCount => _segments.length;
  int get totalGeneratedCount => _totalGeneratedCount;
  int get totalEvictedCount => _totalEvictedCount;
  int get totalInvalidations => _totalInvalidations;
  int get modifiedSampleCount => deformationStore.modifiedSampleCount;
  double get maxRecordedDigDepth => deformationStore.maxRecordedDepth;

  List<int> get sortedSegmentIndices => _segments.keys.toList()..sort();

  double get retainedMinX {
    if (_segments.isEmpty) return 0.0;
    return _segments.values.map((s) => s.startX).reduce(math.min);
  }

  double get retainedMaxX {
    if (_segments.isEmpty) return 0.0;
    return _segments.values.map((s) => s.endX).reduce(math.max);
  }

  /// Synchronizes retained segments with current camera viewport & excavator X.
  TerrainUpdateResult updateTerrainForViewport({
    double cameraCenterX = 0.0,
    double viewportWidth = GameConstants.logicalWidth,
    double excavatorX = 0.0,
    bool force = false,
  }) {
    if (!force &&
        _segments.isNotEmpty &&
        (_lastCamCenterX - cameraCenterX).abs() < 8.0 &&
        (_lastExcavatorX - excavatorX).abs() < 8.0) {
      return const TerrainUpdateResult(addedIndices: [], removedIndices: []);
    }

    _lastCamCenterX = cameraCenterX;
    _lastExcavatorX = excavatorX;

    final halfW = viewportWidth * 0.5;
    // Non-blocking prefetch of any archived regions approaching the camera/excavator horizon.
    final genMinX = cameraCenterX - halfW - config.generateAheadMargin;
    final genMaxX = cameraCenterX + halfW + config.generateAheadMargin;
    unawaited(
      deformationStore.prefetchSampleRange(
        deformationStore.worldXToSampleIndex(genMinX),
        deformationStore.worldXToSampleIndex(genMaxX),
      ),
    );

    final res = generator.updateVisibleSegments(
      activeSegments: _segments,
      cameraLeftX: cameraCenterX - halfW,
      cameraRightX: cameraCenterX + halfW,
      excavatorX: excavatorX,
      deformationStore: deformationStore,
    );
    _totalGeneratedCount += res.addedIndices.length;
    _totalEvictedCount += res.removedIndices.length;
    return res;
  }

  /// Queries active terrain surface height (base + persistent deformation) at [worldX].
  double getGroundHeightAt(double worldX) {
    final idx = generator.segmentIndexForX(worldX);
    final seg = _segments[idx];
    if (seg != null) {
      return seg.sampleHeightAt(worldX);
    }
    return generator.evaluateSurfaceY(worldX) +
        deformationStore.getDepthDeltaAtWorldX(worldX);
  }

  /// Returns the base undisturbed driving grade supporting tracked locomotion safely across trenches.
  double getTrackSupportHeightAt(double worldX) =>
      generator.evaluateSurfaceY(worldX);

  /// Applies bounded bucket-shaped soil deformation when bucket bounds intersect soil.
  ///
  /// When [maxVolumeToRemove] is supplied (e.g. from bucket remaining capacity),
  /// terrain excavation is strictly capped BEFORE removing soil so removed volume
  /// never exceeds what the bucket can accept.
  /// Only invalidates the cached [ui.Picture] of segments owning modified sample columns.
  TerrainDigResult digWithBucket({
    required Vector2 bucketTipWorld,
    required Rect bucketCollisionBoundsWorld,
    required double dt,
    double? customDeformationRadius,
    double? maxVolumeToRemove,
  }) {
    final safeDt = dt.clamp(0.0, 0.05);
    if (safeDt <= 0.0) return const TerrainDigResult();

    if (maxVolumeToRemove != null &&
        (!maxVolumeToRemove.isFinite || maxVolumeToRemove <= 1e-6)) {
      return const TerrainDigResult();
    }

    final radius = math.min(
      customDeformationRadius ?? config.deformationRadius,
      math.max(12.0, bucketCollisionBoundsWorld.width * 0.9),
    );
    final centerX = bucketTipWorld.x;
    final surfaceAtTip = getGroundHeightAt(centerX);
    final penetrationBottomY =
        math.max(bucketTipWorld.y, bucketCollisionBoundsWorld.bottom);

    // Bucket strictly above soil cannot excavate.
    if (penetrationBottomY < surfaceAtTip - 2.0) {
      return const TerrainDigResult();
    }

    final step = config.sampleSpacing;
    int minIdx = ((centerX - radius) / step).floor();
    int maxIdx = ((centerX + radius) / step).ceil();

    // Hard cap samples scanned/mutated per update step.
    final centerIdx = deformationStore.worldXToSampleIndex(centerX);
    if (maxIdx - minIdx + 1 > config.maxSamplesPerUpdate) {
      final halfSpan = config.maxSamplesPerUpdate ~/ 2;
      minIdx = centerIdx - halfSpan;
      maxIdx = centerIdx + halfSpan;
    }

    final maxStep = math.min(
      config.maxDeformationPerUpdate,
      config.digRatePerSecond * safeDt,
    );
    final reachableBottomY = math.min(
      config.baseGroundY + config.maxDigDepth,
      penetrationBottomY + 8.0,
    );

    // Pass 1a: Pre-plan primary cuts without mutating terrain so capacity budget
    // scales the entire curved scoop cleanly instead of discarding excess soil later.
    final plannedCuts = <({int sampleIdx, double baseY, double prevDelta, double desiredAdd})>[];
    double plannedVolume = 0.0;

    for (int sampleIdx = minIdx; sampleIdx <= maxIdx; sampleIdx++) {
      final wx = deformationStore.sampleIndexToWorldX(sampleIdx);
      final r = (wx - centerX).abs() / radius;
      if (r >= 1.0) continue;

      final profileWeight = 0.5 * (1.0 + math.cos(math.pi * r));
      final baseY = generator.evaluateSurfaceY(wx);
      final prevDelta = deformationStore.getDepthDeltaAtIndex(sampleIdx);
      final curY = baseY + prevDelta;

      final targetY = baseY + (reachableBottomY - baseY) * profileWeight;
      if (curY >= targetY - 0.05) continue;

      final maxGainAllowed = config.maxDigDepth - prevDelta;
      final desiredAdd = math.min(
        maxGainAllowed,
        math.min(targetY - curY, maxStep * profileWeight),
      );
      if (desiredAdd < 1e-4) continue;
      if (!deformationStore.canStoreSample(sampleIdx)) continue;

      plannedCuts.add((
        sampleIdx: sampleIdx,
        baseY: baseY,
        prevDelta: prevDelta,
        desiredAdd: desiredAdd,
      ));
      plannedVolume += desiredAdd * step;
    }

    if (plannedCuts.isEmpty || plannedVolume <= 0.0) {
      return const TerrainDigResult();
    }

    final budgetCap = maxVolumeToRemove ?? double.infinity;
    double scale = 1.0;
    if (budgetCap.isFinite && plannedVolume > budgetCap) {
      scale = (budgetCap / plannedVolume).clamp(0.0, 1.0);
    }

    // Check if uniform scaling drops individual depths below addDepthAtIndex precision (1e-4)
    // while meaningful remaining capacity still exists -> concentrate budget at core sample(s).
    final concentrateBudget =
        budgetCap.isFinite && plannedVolume > budgetCap && (plannedCuts.first.desiredAdd * scale) < 1e-4;
    if (concentrateBudget) {
      plannedCuts.sort(
        (a, b) => (a.sampleIdx - centerIdx).abs().compareTo((b.sampleIdx - centerIdx).abs()),
      );
    }

    _modifiedSampleScratch.clear();
    double removedVolume = 0.0;
    int invalidatedCount = 0;

    // Pass 1b: Apply primary excavation cuts strictly within [budgetCap].
    for (final cut in plannedCuts) {
      final remainingBudget = budgetCap.isFinite
          ? math.max(0.0, budgetCap - removedVolume)
          : double.infinity;
      if (remainingBudget <= 1e-6) break;

      final rawAdd = concentrateBudget ? cut.desiredAdd : cut.desiredAdd * scale;
      final cappedAdd = remainingBudget.isFinite
          ? math.min(rawAdd, remainingBudget / step)
          : rawAdd;
      if (cappedAdd < 1e-4) continue;

      if (deformationStore.addDepthAtIndex(cut.sampleIdx, cappedAdd)) {
        final newDelta = deformationStore.getDepthDeltaAtIndex(cut.sampleIdx);
        final deltaGain = math.max(0.0, newDelta - cut.prevDelta);
        if (deltaGain > 0.0) {
          removedVolume += deltaGain * step;
          _modifiedSampleScratch.add(cut.sampleIdx);
        }
        final newY = cut.baseY + newDelta;
        invalidatedCount +=
            _applySampleHeightToActiveSegments(cut.sampleIdx, newY);
      }
    }

    if (_modifiedSampleScratch.isEmpty) {
      return const TerrainDigResult();
    }

    // Pass 2: Gentle local slope smoothing strictly bounded by any remaining volume budget.
    final maxStepDeltaY = step * 0.85;
    for (int pass = 0; pass < 2; pass++) {
      for (int sampleIdx = minIdx - 1; sampleIdx <= maxIdx + 1; sampleIdx++) {
        final remainingBudget = budgetCap.isFinite
            ? math.max(0.0, budgetCap - removedVolume)
            : double.infinity;
        if (remainingBudget <= 1e-4 * step) break;

        final leftD = deformationStore.getDepthDeltaAtIndex(sampleIdx - 1);
        final rightD = deformationStore.getDepthDeltaAtIndex(sampleIdx + 1);
        final prevD = deformationStore.getDepthDeltaAtIndex(sampleIdx);
        final avgNeighbor = 0.5 * (leftD + rightD);
        if (avgNeighbor - prevD > maxStepDeltaY) {
          final desiredTarget =
              math.min(config.maxDigDepth, avgNeighbor - maxStepDeltaY);
          final neededGain = desiredTarget - prevD;
          if (neededGain <= 1e-4) continue;
          final allowedGain = remainingBudget.isFinite
              ? math.min(neededGain, remainingBudget / step)
              : neededGain;
          if (allowedGain <= 1e-4) continue;

          if (deformationStore.setDepthAtIndex(sampleIdx, prevD + allowedGain)) {
            final newD = deformationStore.getDepthDeltaAtIndex(sampleIdx);
            final deltaGain = math.max(0.0, newD - prevD);
            if (deltaGain > 0.0) {
              removedVolume += deltaGain * step;
              _modifiedSampleScratch.add(sampleIdx);
            }
            final wx = deformationStore.sampleIndexToWorldX(sampleIdx);
            final newY = generator.evaluateSurfaceY(wx) + newD;
            invalidatedCount +=
                _applySampleHeightToActiveSegments(sampleIdx, newY);
          }
        }
      }
    }

    _totalInvalidations += invalidatedCount;
    return TerrainDigResult(
      validDig: removedVolume > 0.0 && _modifiedSampleScratch.isNotEmpty,
      removedVolume: removedVolume,
      modifiedSampleCount: _modifiedSampleScratch.length,
      digPosition: bucketTipWorld.clone(),
      invalidatedSegmentCount: invalidatedCount,
    );
  }

  int _applySampleHeightToActiveSegments(int globalSampleIdx, double newY) {
    final perSeg = config.samplesPerSegment;
    // Use floor division so negative sample indices map cleanly to negative segment indices!
    final segIdx = (globalSampleIdx / perSeg).floor();
    final localIdx = globalSampleIdx - segIdx * perSeg;

    int invalidated = 0;
    final seg = _segments[segIdx];
    if (seg != null) {
      final wasCached = seg.hasCachedPicture;
      seg.setLocalHeight(localIdx, newY);
      if (wasCached && !seg.hasCachedPicture) invalidated++;
    }

    // Shared boundary vertex also terminates the left neighbor segment.
    if (localIdx == 0) {
      final prevSeg = _segments[segIdx - 1];
      if (prevSeg != null) {
        final wasCached = prevSeg.hasCachedPicture;
        prevSeg.setLocalHeight(perSeg, newY);
        if (wasCached && !prevSeg.hasCachedPicture) invalidated++;
      }
    }
    return invalidated;
  }

  /// Checks whether every unit across `[minX, maxX]` is covered cleanly without gaps.
  bool coversRangeContinuously(double minX, double maxX) {
    if (_segments.isEmpty) return false;
    final startIdx = generator.segmentIndexForX(minX);
    final endIdx = generator.segmentIndexForX(maxX);
    for (int idx = startIdx; idx <= endIdx; idx++) {
      if (!_segments.containsKey(idx)) return false;
    }
    return true;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final indices = sortedSegmentIndices;
    for (final idx in indices) {
      _segments[idx]?.render(
        canvas,
        showDebugBounds: showSegmentDebug,
        showModifiedSamples: showDiggingDebug,
      );
    }
  }

  @override
  void onRemove() {
    for (final seg in _segments.values) {
      seg.dispose();
    }
    _segments.clear();
    super.onRemove();
  }
}
