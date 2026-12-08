import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Compact serialized representation of a single world-space terrain region.
///
/// Stores sparse `(localOffset, depthDelta)` pairs packed into a compact
/// little-endian binary payload (`10 bytes` per modified sample + `20-byte` header)
/// along with precomputed `totalDepthSum` so global excavated volume can be tracked
/// in O(1) per region without decoding sample arrays or scanning disk.
class ArchivedTerrainRegion {
  ArchivedTerrainRegion({
    required this.regionIndex,
    required this.sampleCount,
    required this.totalDepthSum,
    required this.payload,
  });

  static const int _magic = 0x54524731; // 'TRG1'
  static const int _version = 1;

  final int regionIndex;
  final int sampleCount;
  final double totalDepthSum;
  final Uint8List payload;

  int get byteSize => payload.length;

  /// Serializes [samples] (`localOffset -> depthDelta`) deterministically in ascending offset order.
  static ArchivedTerrainRegion encode({
    required int regionIndex,
    required Map<int, double> samples,
  }) {
    final sortedKeys = samples.keys.toList()..sort();
    final count = sortedKeys.length;
    // Header: magic(4) + version(2) + count(2) + regionIdx(4) + depthSumF64(8) = 20 bytes
    // Entry: uint16 localOffset(2) + float64 depthDelta(8) = 10 bytes (exact zero-drift round-trip)
    const headerBytes = 20;
    const entryBytes = 10;
    final bytes = Uint8List(headerBytes + count * entryBytes);
    final bd = ByteData.sublistView(bytes);

    double depthSum = 0.0;
    int offset = headerBytes;
    for (final k in sortedKeys) {
      final v = samples[k]!;
      depthSum += v;
      bd.setUint16(offset, k, Endian.little);
      bd.setFloat64(offset + 2, v, Endian.little);
      offset += entryBytes;
    }

    bd.setUint32(0, _magic, Endian.little);
    bd.setUint16(4, _version, Endian.little);
    bd.setUint16(6, count, Endian.little);
    bd.setInt32(8, regionIndex, Endian.little);
    bd.setFloat64(12, depthSum, Endian.little);

    return ArchivedTerrainRegion(
      regionIndex: regionIndex,
      sampleCount: count,
      totalDepthSum: depthSum,
      payload: bytes,
    );
  }

  /// Decodes compact binary [bytes] back into `(regionIndex, samples)` or throws [FormatException].
  static ({int regionIndex, int count, double depthSum, Map<int, double> samples})
      decode(Uint8List bytes) {
    const headerBytes = 20;
    const entryBytes = 10;
    if (bytes.length < headerBytes) {
      throw const FormatException('Truncated terrain region archive header.');
    }
    final bd = ByteData.sublistView(bytes);
    final magic = bd.getUint32(0, Endian.little);
    final version = bd.getUint16(4, Endian.little);
    if (magic != _magic || version != _version) {
      throw FormatException(
        'Invalid terrain region archive header (magic=$magic version=$version).',
      );
    }
    final count = bd.getUint16(6, Endian.little);
    final regionIdx = bd.getInt32(8, Endian.little);
    final depthSum = bd.getFloat64(12, Endian.little);
    if (!depthSum.isFinite || depthSum < 0.0) {
      throw const FormatException('Invalid non-finite or negative depthSum.');
    }

    if (bytes.length != headerBytes + count * entryBytes) {
      throw FormatException(
        'Corrupt terrain region payload length: ${bytes.length} vs expected ${headerBytes + count * entryBytes}.',
      );
    }

    final samples = <int, double>{};
    int offset = headerBytes;
    for (int i = 0; i < count; i++) {
      final localIdx = bd.getUint16(offset, Endian.little);
      final depth = bd.getFloat64(offset + 2, Endian.little);
      if (!depth.isFinite || depth < 0.0) {
        throw const FormatException('Invalid negative or non-finite depth.');
      }
      samples[localIdx] = depth;
      offset += entryBytes;
    }

    return (
      regionIndex: regionIdx,
      count: count,
      depthSum: depthSum,
      samples: samples,
    );
  }
}

/// Abstract region archive storage with explicit capacity limits and failure reporting.
abstract class TerrainRegionArchiveBackend {
  int get maxArchivedRegions;
  int get maxArchiveBytes;
  int get archivedRegionCount;
  int get archivedSampleCount;
  int get totalArchiveBytes;
  double get totalArchivedDepthSum;
  int get failureCount;
  String? get lastError;
  bool get isInitialized;

  Future<void> initialize();
  List<int> get archivedRegionIndices;
  bool containsRegion(int regionIndex);
  bool saveRegion(ArchivedTerrainRegion region);
  void queueCheckpoint(ArchivedTerrainRegion region);
  void deleteCheckpoint(int regionIndex);
  Map<int, double>? loadAndRemoveRegion(int regionIndex);
  double regionDepthSum(int regionIndex);
  Future<void> flushPending();
  Future<void> purgePersistedArchive();
  void clear();
}

/// Resolves the production `terrain_archive/` directory under Flutter's application
/// documents directory (`path_provider`) and initializes a [LocalFileTerrainRegionArchive].
///
/// Returns `null` safely if platform path channels are unavailable (e.g., headless unit tests).
Future<LocalFileTerrainRegionArchive?> resolveDefaultPersistentTerrainArchive({
  Directory? overrideRootDirectory,
  int maxArchivedRegions = 4096,
  int maxArchiveBytes = 16 * 1024 * 1024,
}) async {
  try {
    final rootDir =
        overrideRootDirectory ?? await getApplicationDocumentsDirectory();
    final archiveDir = Directory(
      '${rootDir.path}${Platform.pathSeparator}terrain_archive',
    );
    if (!await archiveDir.exists()) {
      await archiveDir.create(recursive: true);
    }
    final archive = LocalFileTerrainRegionArchive(
      directory: archiveDir,
      maxArchivedRegions: maxArchivedRegions,
      maxArchiveBytes: maxArchiveBytes,
    );
    await archive.initialize();
    return archive;
  } catch (_) {
    return null;
  }
}

/// Fast compact in-memory region archive storing cold regions as packed binary payloads.
class MemoryTerrainRegionArchive implements TerrainRegionArchiveBackend {
  MemoryTerrainRegionArchive({
    this.maxArchivedRegions = 4096,
    this.maxArchiveBytes = 16 * 1024 * 1024,
  })  : assert(maxArchivedRegions >= 1),
        assert(maxArchiveBytes >= 256);

  @override
  final int maxArchivedRegions;

  @override
  final int maxArchiveBytes;

  final Map<int, ArchivedTerrainRegion> _regions =
      <int, ArchivedTerrainRegion>{};
  int _totalBytes = 0;
  int _totalSamples = 0;
  double _totalDepthSum = 0.0;
  int _failureCount = 0;
  String? _lastError;
  bool _initialized = true;

  @override
  int get archivedRegionCount => _regions.length;

  @override
  int get archivedSampleCount => _totalSamples;

  @override
  int get totalArchiveBytes => _totalBytes;

  @override
  double get totalArchivedDepthSum => _totalDepthSum;

  @override
  int get failureCount => _failureCount;

  @override
  String? get lastError => _lastError;

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  List<int> get archivedRegionIndices => _regions.keys.toList(growable: false);

  @override
  bool containsRegion(int regionIndex) => _regions.containsKey(regionIndex);

  @override
  double regionDepthSum(int regionIndex) =>
      _regions[regionIndex]?.totalDepthSum ?? 0.0;

  @override
  bool saveRegion(ArchivedTerrainRegion region) {
    final existing = _regions[region.regionIndex];
    final nextBytes =
        _totalBytes - (existing?.byteSize ?? 0) + region.byteSize;
    final nextCount =
        _regions.length - (existing != null ? 1 : 0) + 1;

    if (nextCount > maxArchivedRegions || nextBytes > maxArchiveBytes) {
      _failureCount++;
      _lastError =
          'Terrain archive capacity reached ($nextCount/$maxArchivedRegions regions, $nextBytes/$maxArchiveBytes bytes).';
      return false;
    }

    if (existing != null) {
      _totalBytes -= existing.byteSize;
      _totalSamples -= existing.sampleCount;
      _totalDepthSum -= existing.totalDepthSum;
    }
    _regions[region.regionIndex] = region;
    _totalBytes += region.byteSize;
    _totalSamples += region.sampleCount;
    _totalDepthSum += region.totalDepthSum;
    return true;
  }

  @override
  void queueCheckpoint(ArchivedTerrainRegion region) {
    // In-memory cold archive does not checkpoint hot RAM regions synchronously.
  }

  @override
  void deleteCheckpoint(int regionIndex) {}

  @override
  Map<int, double>? loadAndRemoveRegion(int regionIndex) {
    final existing = _regions.remove(regionIndex);
    if (existing == null) return null;
    _totalBytes -= existing.byteSize;
    _totalSamples -= existing.sampleCount;
    _totalDepthSum -= existing.totalDepthSum;
    try {
      return ArchivedTerrainRegion.decode(existing.payload).samples;
    } catch (e) {
      _failureCount++;
      _lastError = 'Failed decoding archived region $regionIndex: $e';
      _regions[regionIndex] = existing;
      _totalBytes += existing.byteSize;
      _totalSamples += existing.sampleCount;
      _totalDepthSum += existing.totalDepthSum;
      return null;
    }
  }

  @override
  Future<void> flushPending() async {}

  @override
  Future<void> purgePersistedArchive() async {
    clear();
  }

  @override
  void clear() {
    _regions.clear();
    _totalBytes = 0;
    _totalSamples = 0;
    _totalDepthSum = 0.0;
    _failureCount = 0;
    _lastError = null;
  }
}

class _RegionDiskMeta {
  _RegionDiskMeta({
    required this.sampleCount,
    required this.byteSize,
    required this.totalDepthSum,
  });

  final int sampleCount;
  final int byteSize;
  final double totalDepthSum;
}

/// Batched asynchronous local-filesystem region archive backed by atomic binary chunk files.
///
/// Cold spills and lifecycle checkpoints queued via [saveRegion] / [queueCheckpoint] sit in a
/// serialized in-memory write queue and flush asynchronously via temp-file write + atomic rename
/// so `update()` never blocks on disk I/O and crashes never tear existing chunk files.
/// Calling [initialize] (or [initializeSync]) hydrates the persisted index on app restart.
class LocalFileTerrainRegionArchive implements TerrainRegionArchiveBackend {
  LocalFileTerrainRegionArchive({
    required Directory directory,
    this.maxArchivedRegions = 4096,
    this.maxArchiveBytes = 16 * 1024 * 1024,
    this.flushBatchSize = 8,
    this.simulateWriteFailure = false,
  })  : _directory = directory,
        assert(maxArchivedRegions >= 1),
        assert(maxArchiveBytes >= 256),
        assert(flushBatchSize >= 1);

  static final RegExp _regionFilePattern = RegExp(r'^region_(-?\d+)\.bin$');

  final Directory _directory;
  final int flushBatchSize;

  /// Test hook allowing verification of non-destructive disk write failure handling.
  bool simulateWriteFailure;

  @override
  final int maxArchivedRegions;

  @override
  final int maxArchiveBytes;

  final Map<int, _RegionDiskMeta> _index = <int, _RegionDiskMeta>{};
  final LinkedHashMap<int, ArchivedTerrainRegion> _pendingWrites =
      LinkedHashMap<int, ArchivedTerrainRegion>();
  final Map<int, Map<int, double>> _prefetchedRegions =
      <int, Map<int, double>>{};

  int _totalBytes = 0;
  int _totalSamples = 0;
  double _totalDepthSum = 0.0;
  int _failureCount = 0;
  int _corruptedFileCount = 0;
  String? _lastError;
  int _diskWriteCount = 0;
  bool _initialized = false;
  bool _flushScheduled = false;
  Future<void> _activeFlush = Future<void>.value();

  Directory get directory => _directory;

  @override
  int get archivedRegionCount => _index.length;

  @override
  int get archivedSampleCount => _totalSamples;

  @override
  int get totalArchiveBytes => _totalBytes;

  @override
  double get totalArchivedDepthSum => _totalDepthSum;

  @override
  int get failureCount => _failureCount;

  int get corruptedFileCount => _corruptedFileCount;

  @override
  String? get lastError => _lastError;

  @override
  bool get isInitialized => _initialized;

  int get pendingWriteCount => _pendingWrites.length;
  int get diskWriteCount => _diskWriteCount;

  File _fileForRegion(int regionIndex) => File(
        '${_directory.path}${Platform.pathSeparator}region_$regionIndex.bin',
      );

  File _tempFileForRegion(int regionIndex) => File(
        '${_directory.path}${Platform.pathSeparator}region_$regionIndex.bin.tmp',
      );

  static String _basename(String fullPath) {
    final sep = Platform.pathSeparator;
    final idx = fullPath.lastIndexOf(sep);
    return idx >= 0 ? fullPath.substring(idx + 1) : fullPath;
  }

  /// Hydrates archived region metadata from disk on startup without blocking later updates.
  ///
  /// Cleans up leftover `.tmp` files and safely skips corrupted or mismatched region files.
  @override
  Future<void> initialize() async {
    _resetIndexOnly();
    try {
      if (!await _directory.exists()) {
        await _directory.create(recursive: true);
        _initialized = true;
        return;
      }

      final entities = await _directory.list().toList();
      entities.sort((a, b) => a.path.compareTo(b.path));

      for (final entity in entities) {
        if (entity is! File) continue;
        final name = _basename(entity.path);

        // Clean leftover incomplete temp files from prior interrupted writes
        if (name.endsWith('.bin.tmp')) {
          try {
            await entity.delete();
          } catch (_) {}
          continue;
        }

        final match = _regionFilePattern.firstMatch(name);
        if (match == null) continue;
        final expectedIdx = int.tryParse(match.group(1)!);
        if (expectedIdx == null) continue;

        try {
          final bytes = await entity.readAsBytes();
          final decoded = ArchivedTerrainRegion.decode(bytes);
          if (decoded.regionIndex != expectedIdx) {
            throw FormatException(
              'Region index mismatch: file=$expectedIdx payload=${decoded.regionIndex}',
            );
          }
          if (decoded.count == 0) continue;

          if (_index.length >= maxArchivedRegions ||
              _totalBytes + bytes.length > maxArchiveBytes) {
            _failureCount++;
            _lastError =
                'Startup hydration stopped at archive capacity ($maxArchivedRegions regions / $maxArchiveBytes bytes).';
            break;
          }

          _index[expectedIdx] = _RegionDiskMeta(
            sampleCount: decoded.count,
            byteSize: bytes.length,
            totalDepthSum: decoded.depthSum,
          );
          _totalBytes += bytes.length;
          _totalSamples += decoded.count;
          _totalDepthSum += decoded.depthSum;
        } catch (e) {
          _corruptedFileCount++;
          _failureCount++;
          _lastError = 'Skipped corrupted terrain file $name: $e';
        }
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Terrain archive directory initialization failed: $e';
    }
    _initialized = true;
  }

  /// Synchronous variant of [initialize] for deterministic constructor/test setup.
  void initializeSync() {
    _resetIndexOnly();
    try {
      if (!_directory.existsSync()) {
        _directory.createSync(recursive: true);
        _initialized = true;
        return;
      }

      final entities = _directory.listSync()
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final entity in entities) {
        if (entity is! File) continue;
        final name = _basename(entity.path);

        if (name.endsWith('.bin.tmp')) {
          try {
            entity.deleteSync();
          } catch (_) {}
          continue;
        }

        final match = _regionFilePattern.firstMatch(name);
        if (match == null) continue;
        final expectedIdx = int.tryParse(match.group(1)!);
        if (expectedIdx == null) continue;

        try {
          final bytes = entity.readAsBytesSync();
          final decoded = ArchivedTerrainRegion.decode(bytes);
          if (decoded.regionIndex != expectedIdx) {
            throw FormatException(
              'Region index mismatch: file=$expectedIdx payload=${decoded.regionIndex}',
            );
          }
          if (decoded.count == 0) continue;

          if (_index.length >= maxArchivedRegions ||
              _totalBytes + bytes.length > maxArchiveBytes) {
            _failureCount++;
            _lastError =
                'Startup hydration stopped at archive capacity ($maxArchivedRegions regions / $maxArchiveBytes bytes).';
            break;
          }

          _index[expectedIdx] = _RegionDiskMeta(
            sampleCount: decoded.count,
            byteSize: bytes.length,
            totalDepthSum: decoded.depthSum,
          );
          _totalBytes += bytes.length;
          _totalSamples += decoded.count;
          _totalDepthSum += decoded.depthSum;
        } catch (e) {
          _corruptedFileCount++;
          _failureCount++;
          _lastError = 'Skipped corrupted terrain file $name: $e';
        }
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Terrain archive sync initialization failed: $e';
    }
    _initialized = true;
  }

  void _resetIndexOnly() {
    _index.clear();
    _prefetchedRegions.clear();
    _totalBytes = 0;
    _totalSamples = 0;
    _totalDepthSum = 0.0;
  }

  @override
  List<int> get archivedRegionIndices => _index.keys.toList(growable: false);

  @override
  bool containsRegion(int regionIndex) => _index.containsKey(regionIndex);

  @override
  double regionDepthSum(int regionIndex) =>
      _index[regionIndex]?.totalDepthSum ?? 0.0;

  @override
  bool saveRegion(ArchivedTerrainRegion region) {
    final existing = _index[region.regionIndex];
    final nextBytes =
        _totalBytes - (existing?.byteSize ?? 0) + region.byteSize;
    final nextCount = _index.length - (existing != null ? 1 : 0) + 1;

    if (nextCount > maxArchivedRegions || nextBytes > maxArchiveBytes) {
      _failureCount++;
      _lastError =
          'Local file archive capacity reached ($nextCount/$maxArchivedRegions regions, $nextBytes/$maxArchiveBytes bytes).';
      return false;
    }

    if (existing != null) {
      _totalBytes -= existing.byteSize;
      _totalSamples -= existing.sampleCount;
      _totalDepthSum -= existing.totalDepthSum;
    }
    _index[region.regionIndex] = _RegionDiskMeta(
      sampleCount: region.sampleCount,
      byteSize: region.byteSize,
      totalDepthSum: region.totalDepthSum,
    );
    _totalBytes += region.byteSize;
    _totalSamples += region.sampleCount;
    _totalDepthSum += region.totalDepthSum;

    _prefetchedRegions.remove(region.regionIndex);
    _pendingWrites[region.regionIndex] = region;
    _scheduleAsyncFlush();
    return true;
  }

  @override
  void queueCheckpoint(ArchivedTerrainRegion region) {
    if (region.sampleCount == 0) {
      deleteCheckpoint(region.regionIndex);
      return;
    }
    _pendingWrites[region.regionIndex] = region;
    _scheduleAsyncFlush();
  }

  @override
  void deleteCheckpoint(int regionIndex) {
    _pendingWrites.remove(regionIndex);
    _scheduleFileDelete(regionIndex);
  }

  /// Asynchronously preloads an on-disk archived region ahead of viewport entry so
  /// chunk regeneration stays non-blocking during continuous camera motion.
  Future<void> prefetchRegion(int regionIndex) async {
    if (!_index.containsKey(regionIndex) ||
        _pendingWrites.containsKey(regionIndex) ||
        _prefetchedRegions.containsKey(regionIndex)) {
      return;
    }
    try {
      final file = _fileForRegion(regionIndex);
      if (!await file.exists()) return;
      final bytes = await file.readAsBytes();
      final decoded = ArchivedTerrainRegion.decode(bytes);
      if (_index.containsKey(regionIndex) &&
          !_pendingWrites.containsKey(regionIndex)) {
        _prefetchedRegions[regionIndex] = decoded.samples;
      }
    } catch (e) {
      _corruptedFileCount++;
      _failureCount++;
      _lastError = 'Async prefetch failed for region $regionIndex: $e';
    }
  }

  @override
  Map<int, double>? loadAndRemoveRegion(int regionIndex) {
    final meta = _index[regionIndex];
    if (meta == null) return null;

    // 1. Check in-flight write queue first (zero disk I/O)
    final pending = _pendingWrites.remove(regionIndex);
    if (pending != null) {
      try {
        final decoded = ArchivedTerrainRegion.decode(pending.payload).samples;
        _removeMeta(regionIndex, meta);
        return decoded;
      } catch (e) {
        _pendingWrites[regionIndex] = pending;
        _failureCount++;
        _lastError = 'Pending decode failed for region $regionIndex: $e';
        return null;
      }
    }

    // 2. Check async-prefetched cache (zero blocking disk read)
    final prefetched = _prefetchedRegions.remove(regionIndex);
    if (prefetched != null) {
      _removeMeta(regionIndex, meta);
      return prefetched;
    }

    // 3. Direct single-region fallback read when jumped to synchronously
    try {
      final file = _fileForRegion(regionIndex);
      if (!file.existsSync()) {
        _failureCount++;
        _lastError = 'Missing archived terrain file for region $regionIndex.';
        return null;
      }
      final bytes = file.readAsBytesSync();
      final decoded = ArchivedTerrainRegion.decode(bytes);
      if (decoded.regionIndex != regionIndex) {
        throw FormatException(
          'Corrupted region mismatch on disk for $regionIndex',
        );
      }
      _removeMeta(regionIndex, meta);
      return decoded.samples;
    } catch (e) {
      _corruptedFileCount++;
      _failureCount++;
      _lastError = 'Failed reading archived region $regionIndex: $e';
      // Evict broken metadata so future digging in that region is never bricked
      _removeMeta(regionIndex, meta);
      return null;
    }
  }

  void _removeMeta(int regionIndex, _RegionDiskMeta meta) {
    _index.remove(regionIndex);
    _totalBytes -= meta.byteSize;
    _totalSamples -= meta.sampleCount;
    _totalDepthSum -= meta.totalDepthSum;
  }

  void _scheduleFileDelete(int regionIndex) {
    final file = _fileForRegion(regionIndex);
    _activeFlush = Zone.root.run(() {
      return _activeFlush.then((_) async {
        if (_pendingWrites.containsKey(regionIndex)) return;
        try {
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
      });
    });
  }

  void _scheduleAsyncFlush() {
    if (_flushScheduled || _pendingWrites.isEmpty) return;
    _flushScheduled = true;
    _activeFlush = Zone.root.run(() {
      return _activeFlush.then((_) async {
        _flushScheduled = false;
        await _flushBatch();
        if (_pendingWrites.isNotEmpty && !simulateWriteFailure) {
          _scheduleAsyncFlush();
        }
      });
    });
  }

  Future<void> _flushBatch() async {
    if (_pendingWrites.isEmpty) return;
    final batchKeys = _pendingWrites.keys.take(flushBatchSize).toList();
    if (batchKeys.isEmpty) return;

    try {
      if (!await _directory.exists()) {
        await _directory.create(recursive: true);
      }
      for (final key in batchKeys) {
        final region = _pendingWrites[key];
        if (region == null) continue;
        if (simulateWriteFailure) {
          throw const FileSystemException('Simulated terrain write failure');
        }
        final tmpFile = _tempFileForRegion(key);
        final finalFile = _fileForRegion(key);
        await tmpFile.writeAsBytes(region.payload, flush: true);
        await tmpFile.rename(finalFile.path);
        if (identical(_pendingWrites[key], region)) {
          _pendingWrites.remove(key);
        }
        _diskWriteCount++;
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Async batch flush failed: $e';
      // Clean partial temp files if left behind without discarding _pendingWrites!
      for (final key in batchKeys) {
        try {
          final tmp = _tempFileForRegion(key);
          if (await tmp.exists()) {
            await tmp.delete();
          }
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> flushPending() async {
    while (true) {
      await _activeFlush;
      if (_pendingWrites.isEmpty) break;
      final beforeFail = _failureCount;
      _activeFlush = _activeFlush.then((_) => _flushBatch());
      await _activeFlush;
      if (_failureCount > beforeFail) break;
    }
  }

  @override
  Future<void> purgePersistedArchive() async {
    _pendingWrites.clear();
    await _activeFlush;
    _pendingWrites.clear();
    try {
      if (await _directory.exists()) {
        final entities = await _directory.list().toList();
        for (final entity in entities) {
          if (entity is! File) continue;
          final name = _basename(entity.path);
          if (_regionFilePattern.hasMatch(name) || name.endsWith('.bin.tmp')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Failed purging persisted terrain archive: $e';
    }
    clear();
  }

  @override
  void clear() {
    _pendingWrites.clear();
    _prefetchedRegions.clear();
    _index.clear();
    _totalBytes = 0;
    _totalSamples = 0;
    _totalDepthSum = 0.0;
    _failureCount = 0;
    _corruptedFileCount = 0;
    _lastError = null;
    _diskWriteCount = 0;
  }
}
