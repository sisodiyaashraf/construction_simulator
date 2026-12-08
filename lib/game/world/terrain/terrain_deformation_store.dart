import 'dart:collection';
import 'dart:math' as math;

import 'terrain_region_archive.dart';

class _HotRegion {
  final Map<int, double> samples = <int, double>{};
  double depthSum = 0.0;
  bool dirty = false;
}

/// Bounded world-space storage for persistent terrain surface deformations.
///
/// Organizes global integer sample indices (`k = round(worldX / sampleSpacing)`)
/// into fixed-width regions (`regionIdx = (k / regionSize).floor()`), keeping an
/// LRU-bounded working set (`hotSampleCount <= maxStoredSamples`) in fast RAM while
/// compactly spilling cold regions to [archiveBackend] so previously dug trenches
/// never disappear and new terrain remains excavatable throughout long sessions.
class TerrainDeformationStore {
  TerrainDeformationStore({
    required this.sampleSpacing,
    required this.maxDigDepth,
    this.maxStoredSamples = 8192,
    int? regionSize,
    TerrainRegionArchiveBackend? archiveBackend,
  })  : assert(sampleSpacing > 0.0),
        assert(maxDigDepth >= 0.0),
        assert(maxStoredSamples >= 64),
        regionSize = regionSize ??
            math.min(64, math.max(16, maxStoredSamples ~/ 2)),
        archiveBackend = archiveBackend ?? MemoryTerrainRegionArchive() {
    assert(this.regionSize >= 1);
  }

  final double sampleSpacing;
  final double maxDigDepth;
  final int maxStoredSamples;
  final int regionSize;
  final TerrainRegionArchiveBackend archiveBackend;

  // Ordered from Least-Recently-Used (first) to Most-Recently-Used (last).
  final LinkedHashMap<int, _HotRegion> _hotRegions =
      LinkedHashMap<int, _HotRegion>();

  int _hotSampleCount = 0;
  double _hotDepthSum = 0.0;
  double _maxRecordedDepth = 0.0;
  int _spillCount = 0;
  int _restoreCount = 0;
  int _rejectedNewSampleCount = 0;

  /// Number of modified samples currently residing in fast hot RAM (`<= maxStoredSamples`).
  int get hotSampleCount => _hotSampleCount;

  /// Number of modified samples currently archived in cold region storage.
  int get archivedSampleCount => archiveBackend.archivedSampleCount;

  /// Total persistent modified samples across hot RAM and archived storage.
  int get modifiedSampleCount =>
      _hotSampleCount + archiveBackend.archivedSampleCount;

  int get hotRegionCount => _hotRegions.length;
  int get archivedRegionCount => archiveBackend.archivedRegionCount;
  int get spillCount => _spillCount;
  int get restoreCount => _restoreCount;
  int get rejectedNewSampleCount => _rejectedNewSampleCount;
  int get archiveFailureCount => archiveBackend.failureCount;
  String? get lastArchiveError => archiveBackend.lastError;
  int get dirtyHotRegionCount {
    int count = 0;
    for (final r in _hotRegions.values) {
      if (r.dirty) count++;
    }
    return count;
  }

  bool get isHotCacheAtCapacity => _hotSampleCount >= maxStoredSamples;
  bool get isAtCapacity => isHotCacheAtCapacity;

  /// Exact total excavated cross-sectional soil volume (`world px^2`) across
  /// both hot memory regions and cold archived regions in O(1).
  double get totalExcavatedVolume =>
      (_hotDepthSum + archiveBackend.totalArchivedDepthSum) * sampleSpacing;

  double get maxRecordedDepth => _maxRecordedDepth;

  /// Converts a world X coordinate to the nearest global sample index.
  int worldXToSampleIndex(double worldX) => (worldX / sampleSpacing).round();

  double sampleIndexToWorldX(int sampleIndex) => sampleIndex * sampleSpacing;

  int regionIndexForSample(int sampleIndex) =>
      (sampleIndex / regionSize).floor();

  int _localOffsetForSample(int sampleIndex, int regionIdx) =>
      sampleIndex - regionIdx * regionSize;

  /// Returns stored downward depth delta at integer [sampleIndex] (`0.0` if untouched).
  double getDepthDeltaAtIndex(int sampleIndex) {
    final regionIdx = regionIndexForSample(sampleIndex);
    final region = _ensureRegionHotIfModified(regionIdx);
    if (region == null) return 0.0;
    final localIdx = _localOffsetForSample(sampleIndex, regionIdx);
    return region.samples[localIdx] ?? 0.0;
  }

  /// Linearly interpolates stored depth delta at arbitrary [worldX].
  double getDepthDeltaAtWorldX(double worldX) {
    final scaled = worldX / sampleSpacing;
    final i0 = scaled.floor();
    final i1 = i0 + 1;
    final frac = scaled - i0;
    final d0 = getDepthDeltaAtIndex(i0);
    final d1 = getDepthDeltaAtIndex(i1);
    return d0 + (d1 - d0) * frac;
  }

  /// Prefetches any archived regions overlapping `[minSampleIdx..maxSampleIdx]` when
  /// backed by asynchronous disk storage so chunk regeneration remains non-blocking.
  Future<void> prefetchSampleRange(int minSampleIdx, int maxSampleIdx) async {
    final backend = archiveBackend;
    if (backend is! LocalFileTerrainRegionArchive) return;
    final minReg = regionIndexForSample(minSampleIdx);
    final maxReg = regionIndexForSample(maxSampleIdx);
    for (int reg = minReg; reg <= maxReg; reg++) {
      if (!_hotRegions.containsKey(reg) && backend.containsRegion(reg)) {
        await backend.prefetchRegion(reg);
      }
    }
  }

  /// Ensures [archiveBackend] has hydrated any persisted on-disk index on startup.
  Future<void> initializeArchive() => archiveBackend.initialize();

  /// Encodes modified/dirty hot regions into serialized checkpoints for durable storage
  /// without evicting them from hot RAM or double-counting [totalExcavatedVolume].
  void checkpointDirtyHotRegions({bool forceAll = false}) {
    for (final entry in _hotRegions.entries) {
      final region = entry.value;
      if (!forceAll && !region.dirty) continue;
      if (region.samples.isEmpty) {
        archiveBackend.deleteCheckpoint(entry.key);
        region.dirty = false;
        continue;
      }
      final encoded = ArchivedTerrainRegion.encode(
        regionIndex: entry.key,
        samples: region.samples,
      );
      archiveBackend.queueCheckpoint(encoded);
      region.dirty = false;
    }
  }

  /// Queues any pending dirty hot regions and flushes all serialized writes cleanly.
  Future<void> flushPendingArchiveWrites({bool checkpointHot = true}) {
    if (checkpointHot) {
      checkpointDirtyHotRegions();
    }
    return archiveBackend.flushPending();
  }

  /// Returns whether storing one additional new sample at [sampleIndex] is permitted
  /// (already exists, hot capacity available, or cold region spill succeeds).
  bool canStoreSample(int sampleIndex) {
    final regionIdx = regionIndexForSample(sampleIndex);
    final region = _ensureRegionHotIfModified(regionIdx);
    final localIdx = _localOffsetForSample(sampleIndex, regionIdx);
    if (region != null && region.samples.containsKey(localIdx)) {
      return true;
    }
    if (_hotSampleCount < maxStoredSamples) {
      return true;
    }
    return _hasSpillableColdRegion(excludingRegionIdx: regionIdx);
  }

  /// Increases downward excavation depth at [sampleIndex] by [additionalDepth],
  /// clamped strictly within `[0.0, maxDigDepth]`. Returns true if value changed meaningfully.
  bool addDepthAtIndex(int sampleIndex, double additionalDepth) {
    if (!additionalDepth.isFinite || additionalDepth <= 0.0) return false;
    final regionIdx = regionIndexForSample(sampleIndex);
    final localIdx = _localOffsetForSample(sampleIndex, regionIdx);

    final existingRegion = _ensureRegionHotIfModified(regionIdx);
    final prev = existingRegion?.samples[localIdx] ?? 0.0;
    final next = math.min(maxDigDepth, prev + additionalDepth);
    if ((next - prev).abs() < 1e-4) return false;

    final isNewKey =
        existingRegion == null || !existingRegion.samples.containsKey(localIdx);
    if (isNewKey && !_ensureHotCapacityForNewSample(protectRegionIdx: regionIdx)) {
      _rejectedNewSampleCount++;
      return false;
    }

    final targetRegion = _getOrCreateHotRegion(regionIdx);
    if (isNewKey) {
      _hotSampleCount++;
    }
    final gain = next - prev;
    targetRegion.samples[localIdx] = next;
    targetRegion.depthSum += gain;
    targetRegion.dirty = true;
    _hotDepthSum += gain;
    if (next > _maxRecordedDepth) _maxRecordedDepth = next;
    return true;
  }

  /// Sets exact clamped downward depth delta at [sampleIndex] (e.g. slope relaxation).
  bool setDepthAtIndex(int sampleIndex, double newDepth) {
    if (!newDepth.isFinite) return false;
    final clamped = newDepth.clamp(0.0, maxDigDepth);
    final regionIdx = regionIndexForSample(sampleIndex);
    final localIdx = _localOffsetForSample(sampleIndex, regionIdx);

    final existingRegion = _ensureRegionHotIfModified(regionIdx);
    final hasKey =
        existingRegion != null && existingRegion.samples.containsKey(localIdx);
    final prev = hasKey ? existingRegion.samples[localIdx]! : 0.0;
    if ((clamped - prev).abs() < 1e-4) return false;

    if (clamped <= 1e-4) {
      if (!hasKey) return false;
      existingRegion.samples.remove(localIdx);
      existingRegion.depthSum = math.max(0.0, existingRegion.depthSum - prev);
      _hotDepthSum = math.max(0.0, _hotDepthSum - prev);
      _hotSampleCount--;
      if (existingRegion.samples.isEmpty) {
        _hotRegions.remove(regionIdx);
        archiveBackend.deleteCheckpoint(regionIdx);
      } else {
        existingRegion.dirty = true;
      }
      return true;
    }

    if (!hasKey && !_ensureHotCapacityForNewSample(protectRegionIdx: regionIdx)) {
      _rejectedNewSampleCount++;
      return false;
    }

    final targetRegion = _getOrCreateHotRegion(regionIdx);
    if (!hasKey) {
      _hotSampleCount++;
    }
    final diff = clamped - prev;
    targetRegion.samples[localIdx] = clamped;
    targetRegion.depthSum += diff;
    targetRegion.dirty = true;
    _hotDepthSum += diff;
    if (clamped > _maxRecordedDepth) _maxRecordedDepth = clamped;
    return true;
  }

  _HotRegion? _ensureRegionHotIfModified(int regionIdx) {
    final hot = _hotRegions[regionIdx];
    if (hot != null) {
      // Refresh LRU order (O(1))
      _hotRegions.remove(regionIdx);
      _hotRegions[regionIdx] = hot;
      return hot;
    }

    if (!archiveBackend.containsRegion(regionIdx)) {
      return null;
    }

    final restoredSamples = archiveBackend.loadAndRemoveRegion(regionIdx);
    if (restoredSamples == null) {
      return null;
    }

    // Spill cold regions first if needed so hot RAM remains strictly <= maxStoredSamples
    while (_hotSampleCount + restoredSamples.length > maxStoredSamples) {
      if (!_evictLruColdRegion(protectRegionIdx: regionIdx)) {
        // Cannot free enough hot RAM without violating capacity -> put restored back safely
        archiveBackend.saveRegion(
          ArchivedTerrainRegion.encode(
            regionIndex: regionIdx,
            samples: restoredSamples,
          ),
        );
        return null;
      }
    }

    final restored = _HotRegion();
    double sum = 0.0;
    for (final e in restoredSamples.entries) {
      restored.samples[e.key] = e.value;
      sum += e.value;
      if (e.value > _maxRecordedDepth) _maxRecordedDepth = e.value;
    }
    restored.depthSum = sum;
    // Mark dirty so deleting the cold disk entry preserves the region if re-checkpointed before eviction.
    restored.dirty = true;
    _hotRegions[regionIdx] = restored;
    _hotSampleCount += restored.samples.length;
    _hotDepthSum += sum;
    _restoreCount++;
    return restored;
  }

  _HotRegion _getOrCreateHotRegion(int regionIdx) {
    final existing = _hotRegions.remove(regionIdx);
    if (existing != null) {
      _hotRegions[regionIdx] = existing;
      return existing;
    }
    final created = _HotRegion();
    _hotRegions[regionIdx] = created;
    return created;
  }

  bool _ensureHotCapacityForNewSample({required int protectRegionIdx}) {
    if (_hotSampleCount < maxStoredSamples) return true;
    while (_hotSampleCount >= maxStoredSamples) {
      if (!_evictLruColdRegion(protectRegionIdx: protectRegionIdx)) {
        return false;
      }
    }
    return true;
  }

  bool _hasSpillableColdRegion({required int excludingRegionIdx}) {
    for (final key in _hotRegions.keys) {
      if (key != excludingRegionIdx) return true;
    }
    return false;
  }

  bool _evictLruColdRegion({required int protectRegionIdx}) {
    int? candidateIdx;
    for (final key in _hotRegions.keys) {
      if (key != protectRegionIdx) {
        candidateIdx = key;
        break;
      }
    }
    // Single oversized hot region fallback only if multiple regions cannot be isolated
    if (candidateIdx == null) return false;

    final cold = _hotRegions[candidateIdx]!;
    if (cold.samples.isEmpty) {
      _hotRegions.remove(candidateIdx);
      return true;
    }

    final encoded = ArchivedTerrainRegion.encode(
      regionIndex: candidateIdx,
      samples: cold.samples,
    );
    if (!archiveBackend.saveRegion(encoded)) {
      // Never discard cold region if archiving failed or archive limit reached!
      return false;
    }

    _hotRegions.remove(candidateIdx);
    _hotSampleCount -= cold.samples.length;
    _hotDepthSum = math.max(0.0, _hotDepthSum - cold.depthSum);
    _spillCount++;
    return true;
  }

  /// Safely detects legacy multi-sample V-shaped trench spikes across hot and archived
  /// regions and deterministically rounds them via conservative mass redistribution.
  ///
  /// Preserves exact [totalExcavatedVolume] (`< 1e-6` drift), skips already-rounded
  /// slopes (`<= sampleSpacing * 0.90`) and isolated single-sample probes, and never
  /// erases saved terrain. Returns count of relaxed sample columns.
  int migrateLegacySharpTrenches({
    double minSpikeDepth = 30.0,
    int passes = 4,
  }) {
    final regionIndices = <int>{
      ..._hotRegions.keys,
      ...archiveBackend.archivedRegionIndices,
    }.toList()
      ..sort();
    if (regionIndices.isEmpty) return 0;

    final maxSlopeDelta = sampleSpacing * 0.90;
    final minSpikeExcess = sampleSpacing * 0.45;
    final candidateSamples = <int>{};

    for (final regIdx in regionIndices) {
      final region = _ensureRegionHotIfModified(regIdx);
      if (region == null || region.samples.length < 3) continue;
      final base = regIdx * regionSize;
      for (final localIdx in region.samples.keys) {
        final k = base + localIdx;
        final d = getDepthDeltaAtIndex(k);
        if (d < minSpikeDepth) continue;
        final leftD = getDepthDeltaAtIndex(k - 1);
        final rightD = getDepthDeltaAtIndex(k + 1);
        if (leftD <= 1e-4 || rightD <= 1e-4) continue;
        final maxEdge = math.max((d - leftD).abs(), (d - rightD).abs());
        final excess = d - 0.5 * (leftD + rightD);
        if (maxEdge > maxSlopeDelta && excess > minSpikeExcess) {
          for (int offset = -2; offset <= 2; offset++) {
            candidateSamples.add(k + offset);
          }
        }
      }
    }

    if (candidateSamples.isEmpty) return 0;

    final sortedSamples = candidateSamples.toList()..sort();
    final relaxedSet = <int>{};

    for (int pass = 0; pass < passes; pass++) {
      bool changedAny = false;
      for (final k in sortedSamples) {
        final d = getDepthDeltaAtIndex(k);
        final leftD = getDepthDeltaAtIndex(k - 1);
        final rightD = getDepthDeltaAtIndex(k + 1);
        final avgNeighbor = 0.5 * (leftD + rightD);
        final excess = d - avgNeighbor;
        if (excess <= minSpikeExcess) continue;

        final transferTotal = excess * 0.52;
        final leftRoom = math.max(0.0, d - leftD - sampleSpacing * 0.30);
        final rightRoom = math.max(0.0, d - rightD - sampleSpacing * 0.30);
        final maxLeftGain = math.min(maxDigDepth - leftD, leftRoom);
        final maxRightGain = math.min(maxDigDepth - rightD, rightRoom);

        var wantLeft = transferTotal * 0.5;
        var wantRight = transferTotal * 0.5;
        final leftGain = math.min(wantLeft, maxLeftGain);
        final rightGain = math.min(wantRight, maxRightGain);
        final totalMoved = leftGain + rightGain;
        if (totalMoved <= 1e-4) continue;

        final newCenter = d - totalMoved;
        if (newCenter < 0.0) continue;

        // Apply only if both neighbors can accept safely without overflow, conserving sum strictly.
        if (canStoreSample(k - 1) && canStoreSample(k + 1)) {
          setDepthAtIndex(k - 1, leftD + leftGain);
          setDepthAtIndex(k + 1, rightD + rightGain);
          setDepthAtIndex(k, newCenter);
          relaxedSet
            ..add(k - 1)
            ..add(k)
            ..add(k + 1);
          changedAny = true;
        }
      }
      if (!changedAny) break;
    }

    return relaxedSet.length;
  }

  /// Iterates currently hot sample entries `(globalSampleIndex -> depthDelta)`.
  Iterable<MapEntry<int, double>> get entries sync* {
    for (final regionEntry in _hotRegions.entries) {
      final base = regionEntry.key * regionSize;
      for (final sampleEntry in regionEntry.value.samples.entries) {
        yield MapEntry(base + sampleEntry.key, sampleEntry.value);
      }
    }
  }

  void clear() {
    _hotRegions.clear();
    archiveBackend.clear();
    _hotSampleCount = 0;
    _hotDepthSum = 0.0;
    _spillCount = 0;
    _restoreCount = 0;
    _rejectedNewSampleCount = 0;
    _maxRecordedDepth = 0.0;
  }
}
