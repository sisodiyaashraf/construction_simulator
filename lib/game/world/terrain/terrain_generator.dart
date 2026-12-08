import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'terrain_config.dart';
import 'terrain_deformation_store.dart';
import 'terrain_segment.dart';

/// Result returned when updating visible terrain segments around the camera.
class TerrainUpdateResult {
  const TerrainUpdateResult({
    required this.addedIndices,
    required this.removedIndices,
  });

  final List<int> addedIndices;
  final List<int> removedIndices;

  bool get changed => addedIndices.isNotEmpty || removedIndices.isNotEmpty;
}

/// Deterministic generator and lifecycle manager for continuous side-view terrain chunks.
///
/// Guarantees adjacent segments share identical boundary heights via pure world-coordinate
/// sampling functions parameterized by [TerrainConfig.seed].
class TerrainGenerator {
  const TerrainGenerator({
    this.config = const TerrainConfig(),
  });

  final TerrainConfig config;

  int segmentIndexForX(double worldX) =>
      (worldX / config.segmentWidth).floor();

  /// Continuous ground surface evaluation at [worldX].
  ///
  /// Stage 15.1 maintains a flat drivable grade at `config.baseGroundY` (`120.0`) so
  /// excavator tracks stay aligned flush; uneven heightfields plug in here in Stage 15.2.
  double evaluateSurfaceY(double worldX) {
    if (config.flatDrivableGrade) {
      return config.baseGroundY;
    }
    final phase = (config.seed % 997) * 0.013;
    return config.baseGroundY +
        math.sin(worldX * 0.0045 + phase) * 6.0 +
        math.cos(worldX * 0.011 + phase * 1.7) * 2.5;
  }

  /// Continuous topsoil/subsoil strata boundary wave evaluated in world space.
  double evaluateTopsoilStrataY(double worldX) {
    final phase = (config.seed % 733) * 0.019;
    return config.baseGroundY +
        42.0 +
        math.sin(worldX * 0.007 + phase) * 8.0 +
        math.cos(worldX * 0.018 + phase) * 4.0;
  }

  /// Continuous deeper gravel boundary wave evaluated in world space.
  double evaluateSubsoilStrataY(double worldX) {
    final phase = (config.seed % 613) * 0.023;
    return config.baseGroundY +
        118.0 +
        math.cos(worldX * 0.0055 + phase) * 11.0 +
        math.sin(worldX * 0.015 + phase * 1.3) * 5.0;
  }

  /// Creates segment #[index] deterministically without mutating or checking other segments.
  ///
  /// When [deformationStore] is provided, persisted world-space depth deltas are applied
  /// directly onto the generated surface sample array so previously excavated terrain
  /// reappears seamlessly across segment eviction and regeneration.
  TerrainSegment createSegment(
    int index, {
    TerrainDeformationStore? deformationStore,
  }) {
    final startX = index * config.segmentWidth;
    final endX = startX + config.segmentWidth;
    final count = config.samplesPerSegment;
    final step = config.segmentWidth / count;
    final baseSampleIndex = index * count;

    final surfaceHeights = List<double>.generate(
      count + 1,
      (i) {
        final wx = i == count ? endX : startX + i * step;
        final baseY = evaluateSurfaceY(wx);
        final delta =
            deformationStore?.getDepthDeltaAtIndex(baseSampleIndex + i) ?? 0.0;
        return baseY + delta;
      },
      growable: false,
    );
    final topsoilHeights = List<double>.generate(
      count + 1,
      (i) => evaluateTopsoilStrataY(i == count ? endX : startX + i * step),
      growable: false,
    );
    final subsoilHeights = List<double>.generate(
      count + 1,
      (i) => evaluateSubsoilStrataY(i == count ? endX : startX + i * step),
      growable: false,
    );

    final details = _generateDetails(index, startX, endX);

    return TerrainSegment(
      index: index,
      startX: startX,
      endX: endX,
      baseGroundY: config.baseGroundY,
      soilDepth: config.soilDepth,
      surfaceHeights: surfaceHeights,
      topsoilStrataHeights: topsoilHeights,
      subsoilStrataHeights: subsoilHeights,
      details: details,
    );
  }

  List<TerrainVisualDetail> _generateDetails(
    int index,
    double startX,
    double endX,
  ) {
    // Deterministic hash seed unique to (config.seed, index), safe for negative indices.
    final mixedSeed = (config.seed ^ (index * 73856093)) & 0x7fffffff;
    final rng = math.Random(mixedSeed);
    final items = <TerrainVisualDetail>[];

    // Keep stones/pebbles safely inside [startX + 14, endX - 14] so zero clipping occurs at borders.
    const pad = 14.0;
    final span = math.max(20.0, (endX - startX) - pad * 2);

    // Embedded rocks/pebbles in subsoil & gravel bands
    const stoneColors = [
      Color(0xFF6D6A65),
      Color(0xFF8C867E),
      Color(0xFF4F4B46),
      Color(0xFFA0988B),
    ];
    for (int i = 0; i < 18; i++) {
      final wx = startX + pad + rng.nextDouble() * span;
      final wy = config.baseGroundY + 34.0 + rng.nextDouble() * (config.soilDepth - 54.0);
      items.add(
        TerrainVisualDetail(
          worldX: wx,
          worldY: wy,
          radiusX: 3.5 + rng.nextDouble() * 8.5,
          radiusY: 2.5 + rng.nextDouble() * 5.0,
          color: stoneColors[i % stoneColors.length],
          kind: 0,
        ),
      );
    }

    // Subtle dirt clods near topsoil
    for (int i = 0; i < 8; i++) {
      final wx = startX + pad + rng.nextDouble() * span;
      final wy = config.baseGroundY + 18.0 + rng.nextDouble() * 24.0;
      items.add(
        TerrainVisualDetail(
          worldX: wx,
          worldY: wy,
          radiusX: 5.0 + rng.nextDouble() * 8.0,
          radiusY: 2.2 + rng.nextDouble() * 3.0,
          color: const Color(0xFF4E342E).withAlpha(140),
          kind: 1,
        ),
      );
    }

    // Grass tufts strictly along shoulder line
    for (int i = 0; i < 10; i++) {
      final wx = startX + pad + rng.nextDouble() * span;
      items.add(
        TerrainVisualDetail(
          worldX: wx,
          worldY: config.baseGroundY,
          radiusX: 3.0 + rng.nextDouble() * 2.5,
          radiusY: 3.0 + rng.nextDouble() * 4.5,
          color: const Color(0xFF558B2F),
          kind: 2,
        ),
      );
    }

    return items;
  }

  /// Synchronizes [activeSegments] with the visible viewport [cameraLeftX..cameraRightX]
  /// and guarantees the segment(s) under [excavatorX] are never evicted.
  TerrainUpdateResult updateVisibleSegments({
    required Map<int, TerrainSegment> activeSegments,
    required double cameraLeftX,
    required double cameraRightX,
    required double excavatorX,
    TerrainDeformationStore? deformationStore,
  }) {
    final genMinX = cameraLeftX - config.generateAheadMargin;
    final genMaxX = cameraRightX + config.generateAheadMargin;
    final minRequiredIdx = segmentIndexForX(genMinX);
    final maxRequiredIdx = segmentIndexForX(genMaxX);
    final excavatorIdx = segmentIndexForX(excavatorX);

    final added = <int>[];
    for (int idx = minRequiredIdx; idx <= maxRequiredIdx; idx++) {
      if (!activeSegments.containsKey(idx)) {
        activeSegments[idx] = createSegment(
          idx,
          deformationStore: deformationStore,
        );
        added.add(idx);
      }
    }
    // Always guarantee excavator's own segment and immediate neighbors exist
    for (int idx = excavatorIdx - 1; idx <= excavatorIdx + 1; idx++) {
      if (!activeSegments.containsKey(idx)) {
        activeSegments[idx] = createSegment(
          idx,
          deformationStore: deformationStore,
        );
        added.add(idx);
      }
    }

    final keepMinIdx = segmentIndexForX(cameraLeftX - config.retainBehindMargin);
    final keepMaxIdx = segmentIndexForX(cameraRightX + config.retainBehindMargin);

    bool isProtected(int idx) {
      final inRetainRange = idx >= keepMinIdx && idx <= keepMaxIdx;
      final nearExcavator = (idx - excavatorIdx).abs() <= 1;
      return inRetainRange || nearExcavator;
    }

    final removed = <int>[];
    final toRemove = activeSegments.keys.where((idx) => !isProtected(idx)).toList();
    for (final idx in toRemove) {
      activeSegments.remove(idx)?.dispose();
      removed.add(idx);
    }

    // Hard memory cap fallback: prune farthest non-visible/non-excavator segments
    if (activeSegments.length > config.maxRetainedSegments) {
      final camCenter = (cameraLeftX + cameraRightX) * 0.5;
      final candidates = activeSegments.keys
          .where((idx) =>
              (idx < minRequiredIdx || idx > maxRequiredIdx) &&
              (idx - excavatorIdx).abs() > 1)
          .toList()
        ..sort((a, b) {
          final da = ((a + 0.5) * config.segmentWidth - camCenter).abs();
          final db = ((b + 0.5) * config.segmentWidth - camCenter).abs();
          return db.compareTo(da);
        });

      while (activeSegments.length > config.maxRetainedSegments &&
          candidates.isNotEmpty) {
        final evictIdx = candidates.removeAt(0);
        activeSegments.remove(evictIdx)?.dispose();
        removed.add(evictIdx);
      }
    }

    return TerrainUpdateResult(addedIndices: added, removedIndices: removed);
  }
}
