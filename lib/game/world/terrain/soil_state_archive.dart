import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path_provider/path_provider.dart';

import '../../../core/constants/game_constants.dart';
import '../../components/excavator/excavator_bucket_soil.dart';

/// Immutable persisted representation of one dumped soil deposit mound.
class PersistedSoilDeposit {
  const PersistedSoilDeposit({
    required this.id,
    required this.worldX,
    required this.baseGroundY,
    required this.groundRelativeOffset,
    required this.volume,
    required this.category,
    required this.visualSeed,
  });

  final String id;
  final double worldX;
  final double baseGroundY;
  final double groundRelativeOffset;
  final double volume;
  final SoilCategory category;
  final int visualSeed;

  Map<String, dynamic> toJsonMap() => {
        'id': id,
        'world_x': worldX,
        'base_ground_y': baseGroundY,
        'ground_relative_offset': groundRelativeOffset,
        'volume': volume,
        'category': category.name,
        'visual_seed': visualSeed,
      };

  static PersistedSoilDeposit fromJsonMap(
    Map<String, dynamic> map, {
    required int fallbackSeq,
  }) {
    final rawWorldX = map['world_x'];
    final rawVolume = map['volume'];
    if (rawWorldX is! num || rawVolume is! num) {
      throw const FormatException('Missing numeric world_x or volume.');
    }
    final worldX = rawWorldX.toDouble();
    final volume = rawVolume.toDouble();
    if (!worldX.isFinite || !volume.isFinite || volume <= 0.0) {
      throw const FormatException('Invalid non-finite or non-positive deposit values.');
    }

    final baseGroundY = (map['base_ground_y'] as num?)?.toDouble() ??
        GameConstants.groundSurfaceY;
    final groundRel =
        (map['ground_relative_offset'] as num?)?.toDouble() ?? 0.0;
    if (!baseGroundY.isFinite || !groundRel.isFinite) {
      throw const FormatException('Invalid non-finite deposit ground reference.');
    }

    final categoryName = map['category'] as String? ?? SoilCategory.mixed.name;
    final category = SoilCategory.values.firstWhere(
      (c) => c.name == categoryName,
      orElse: () => throw FormatException('Invalid deposit soil category: $categoryName'),
    );

    final rawId = map['id'];
    final id = (rawId is String && rawId.trim().isNotEmpty)
        ? rawId.trim()
        : 'dep_$fallbackSeq';

    final rawSeed = map['visual_seed'];
    final visualSeed = rawSeed is num
        ? rawSeed.toInt()
        : ((worldX.round() * 31337) ^ (fallbackSeq * 7919)) & 0x7fffffff;

    return PersistedSoilDeposit(
      id: id,
      worldX: worldX,
      baseGroundY: baseGroundY,
      groundRelativeOffset: groundRel,
      volume: volume,
      category: category,
      visualSeed: visualSeed,
    );
  }
}

/// Versioned complete soil state snapshot covering bucket load, deposits, and accounting.
class SoilStateSnapshot {
  const SoilStateSnapshot({
    this.schemaVersion = currentSchemaVersion,
    this.worldGeneration = 1,
    required this.bucketVolume,
    required this.bucketCapacity,
    required this.bucketCategory,
    required this.deposits,
    required this.nextDepositSeq,
    required this.cumulativeAddedVolume,
    required this.totalCollectedTracked,
    required this.totalDumpedTracked,
    this.inTransferVolume = 0.0,
    this.truckCargoVolume = 0.0,
    this.truckBedAngleRad = 0.0,
    this.activeVehicleType = 'excavator',
    this.vehicleStates = const <String, dynamic>{},
    this.physicsObjects = const <Map<String, dynamic>>[],
  });

  static const int currentSchemaVersion = 2;
  static const int minSupportedSchemaVersion = 1;

  final int schemaVersion;
  final int worldGeneration;
  final double bucketVolume;
  final double bucketCapacity;
  final SoilCategory bucketCategory;
  final List<PersistedSoilDeposit> deposits;
  final int nextDepositSeq;
  final double cumulativeAddedVolume;
  final double totalCollectedTracked;
  final double totalDumpedTracked;
  final double inTransferVolume;
  final double truckCargoVolume;
  final double truckBedAngleRad;
  final String activeVehicleType;
  final Map<String, dynamic> vehicleStates;
  final List<Map<String, dynamic>> physicsObjects;

  double get totalDepositedVolume {
    double sum = 0.0;
    for (final d in deposits) {
      sum += d.volume;
    }
    return sum;
  }

  double get totalAccountedSoil =>
      bucketVolume + truckCargoVolume + totalDepositedVolume + inTransferVolume;

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': currentSchemaVersion,
        'world_generation': worldGeneration,
        'bucket': {
          'current_volume': bucketVolume,
          'max_capacity': bucketCapacity,
          'category': bucketCategory.name,
        },
        'deposits': [for (final d in deposits) d.toJsonMap()],
        'metadata': {
          'next_deposit_seq': nextDepositSeq,
          'cumulative_added_volume': cumulativeAddedVolume,
          'total_collected_tracked': totalCollectedTracked,
          'total_dumped_tracked': totalDumpedTracked,
          'in_transfer_volume': inTransferVolume,
          'truck_cargo_volume': truckCargoVolume,
          'truck_bed_angle_rad': truckBedAngleRad,
          'active_vehicle_type': activeVehicleType,
          if (vehicleStates.isNotEmpty) 'vehicle_states': vehicleStates,
          if (physicsObjects.isNotEmpty) 'physics_objects': physicsObjects,
        },
        'accounting': {
          'bucket_volume': bucketVolume,
          'truck_cargo_volume': truckCargoVolume,
          'deposited_volume': totalDepositedVolume,
          'in_transfer_volume': inTransferVolume,
          'total_soil_volume': totalAccountedSoil,
        },
      };

  /// Serializes this snapshot with a deterministic FNV-1a integrity digest.
  String encodeJson() {
    final payload = _corePayloadMap();
    final canonical = jsonEncode(payload);
    final digest = computeChecksum(canonical);
    return jsonEncode({
      ...payload,
      'checksum': digest,
    });
  }

  /// Deterministic FNV-1a 32-bit hex digest for payload integrity checks.
  static String computeChecksum(String input) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// Decodes and strictly validates versioned JSON (supporting schema v1 and v2).
  static SoilStateSnapshot decodeJson(
    String rawJson, {
    int maxDeposits = GameConstants.defaultMaxSoilDeposits,
  }) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Soil state root must be a JSON object.');
    }

    final rawVersion = decoded['schema_version'];
    if (rawVersion is! int ||
        rawVersion < minSupportedSchemaVersion ||
        rawVersion > currentSchemaVersion) {
      throw FormatException('Unsupported soil state schema_version: $rawVersion');
    }

    // Verify integrity checksum for v2 payloads (optional on legacy v1)
    final checksum = decoded['checksum'];
    if (rawVersion >= 2) {
      if (checksum is! String || checksum.isEmpty) {
        throw const FormatException('Missing soil state integrity checksum.');
      }
      final unsignedCopy = Map<String, dynamic>.from(decoded)
        ..remove('checksum');
      final expected = computeChecksum(jsonEncode(unsignedCopy));
      if (checksum != expected) {
        throw FormatException(
          'Soil state integrity checksum mismatch (expected $expected, got $checksum).',
        );
      }
    }

    final rawBucket = decoded['bucket'];
    if (rawBucket is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid bucket object.');
    }
    final rawBucketVol = rawBucket['current_volume'];
    final rawBucketCap = rawBucket['max_capacity'];
    if (rawBucketVol is! num || rawBucketCap is! num) {
      throw const FormatException('Missing numeric bucket volume or capacity.');
    }
    final bucketCap = rawBucketCap.toDouble();
    final bucketVol = rawBucketVol.toDouble();
    if (!bucketCap.isFinite ||
        bucketCap <= 0.0 ||
        !bucketVol.isFinite ||
        bucketVol < 0.0) {
      throw const FormatException('Invalid bucket capacity or negative volume.');
    }
    final clampedBucketVol = bucketVol.clamp(0.0, bucketCap).toDouble();

    final bucketCatStr =
        rawBucket['category'] as String? ?? SoilCategory.mixed.name;
    final bucketCat = SoilCategory.values.firstWhere(
      (c) => c.name == bucketCatStr,
      orElse: () =>
          throw FormatException('Invalid bucket soil category: $bucketCatStr'),
    );

    final rawDeposits = decoded['deposits'];
    if (rawDeposits is! List) {
      throw const FormatException('Missing or invalid deposits list.');
    }
    final deposits = <PersistedSoilDeposit>[];
    final seenIds = <String>{};
    for (int i = 0; i < rawDeposits.length; i++) {
      final entry = rawDeposits[i];
      if (entry is! Map<String, dynamic>) {
        throw FormatException('Deposit entry $i is not a JSON object.');
      }
      final parsed = PersistedSoilDeposit.fromJsonMap(entry, fallbackSeq: i + 1);
      if (!seenIds.add(parsed.id)) {
        throw FormatException('Duplicate persisted deposit id: ${parsed.id}');
      }
      deposits.add(parsed);
    }

    final meta = decoded['metadata'] as Map<String, dynamic>? ?? const {};
    final nextSeq = math.max(
      deposits.length + 1,
      (meta['next_deposit_seq'] as num?)?.toInt() ?? (deposits.length + 1),
    );
    final cumulativeAdded =
        (meta['cumulative_added_volume'] as num?)?.toDouble() ??
            deposits.fold<double>(0.0, (s, d) => s + d.volume);
    final collectedTracked =
        (meta['total_collected_tracked'] as num?)?.toDouble() ??
            (clampedBucketVol +
                deposits.fold<double>(0.0, (s, d) => s + d.volume));
    final dumpedTracked =
        (meta['total_dumped_tracked'] as num?)?.toDouble() ??
            deposits.fold<double>(0.0, (s, d) => s + d.volume);
    final inTransfer =
        (meta['in_transfer_volume'] as num?)?.toDouble() ?? 0.0;

    if (!cumulativeAdded.isFinite ||
        cumulativeAdded < 0.0 ||
        !collectedTracked.isFinite ||
        collectedTracked < 0.0 ||
        !dumpedTracked.isFinite ||
        dumpedTracked < 0.0 ||
        !inTransfer.isFinite ||
        inTransfer < 0.0) {
      throw const FormatException('Invalid negative or non-finite metadata.');
    }

    // Validate explicit accounting consistency when present
    final acc = decoded['accounting'];
    if (acc is Map<String, dynamic>) {
      final accDep = (acc['deposited_volume'] as num?)?.toDouble();
      final actualDep = deposits.fold<double>(0.0, (s, d) => s + d.volume);
      if (accDep != null && (accDep - actualDep).abs() > 1e-2) {
        throw FormatException(
          'Accounting mismatch: recorded deposited=$accDep vs actual=$actualDep.',
        );
      }
    }

    final worldGen = (decoded['world_generation'] as num?)?.toInt() ?? 1;
    final truckCargo = (meta['truck_cargo_volume'] as num?)?.toDouble() ?? 0.0;
    final truckBedAngle = (meta['truck_bed_angle_rad'] as num?)?.toDouble() ?? 0.0;
    final activeVeh = (meta['active_vehicle_type'] as String?) ?? 'excavator';
    final rawVehStates = meta['vehicle_states'];
    final vehStates = rawVehStates is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawVehStates)
        : const <String, dynamic>{};
    final rawPhysObjs = meta['physics_objects'];
    final physObjs = <Map<String, dynamic>>[];
    if (rawPhysObjs is List) {
      for (final item in rawPhysObjs) {
        if (item is Map<String, dynamic>) {
          physObjs.add(Map<String, dynamic>.from(item));
        }
      }
    }

    return SoilStateSnapshot(
      schemaVersion: rawVersion,
      worldGeneration: worldGen,
      bucketVolume: clampedBucketVol,
      bucketCapacity: bucketCap,
      bucketCategory: bucketCat,
      deposits: deposits,
      nextDepositSeq: nextSeq,
      cumulativeAddedVolume: cumulativeAdded,
      totalCollectedTracked: collectedTracked,
      totalDumpedTracked: dumpedTracked,
      inTransferVolume: inTransfer,
      truckCargoVolume: truckCargo,
      truckBedAngleRad: truckBedAngle,
      activeVehicleType: activeVeh,
      vehicleStates: vehStates,
      physicsObjects: physObjs,
    );
  }
}

/// Abstract storage backend for atomic serialized bucket + soil deposit persistence.
abstract class SoilStateArchiveBackend {
  bool get isInitialized;
  bool get hasSavedState;
  int get failureCount;
  int get corruptedCount;
  String? get lastError;
  int get acceptedGeneration;
  SoilStateSnapshot? get loadedSnapshot;

  Future<void> initialize();
  void setAcceptedGeneration(int generation);
  bool queueSave(SoilStateSnapshot snapshot);
  Future<void> flushPending();
  Future<void> purgeAndAdvanceGeneration(int nextGeneration);
  void clear();
}

/// Resolves the production `soil_state.json` archive inside `terrain_archive/`
/// under Flutter's application documents directory (`path_provider`).
///
/// Returns `null` safely if platform path channels are unavailable (e.g., headless tests).
Future<LocalFileSoilStateArchive?> resolveDefaultPersistentSoilStateArchive({
  Directory? overrideDirectory,
}) async {
  try {
    final Directory archiveDir;
    if (overrideDirectory != null) {
      archiveDir = overrideDirectory;
    } else {
      final rootDir = await getApplicationDocumentsDirectory();
      archiveDir = Directory(
        '${rootDir.path}${Platform.pathSeparator}terrain_archive',
      );
    }
    if (!await archiveDir.exists()) {
      await archiveDir.create(recursive: true);
    }
    final archive = LocalFileSoilStateArchive(directory: archiveDir);
    await archive.initialize();
    return archive;
  } catch (_) {
    return null;
  }
}

/// Fast in-memory [SoilStateArchiveBackend] for unit tests and ephemeral worlds.
class MemorySoilStateArchive implements SoilStateArchiveBackend {
  SoilStateSnapshot? _snapshot;
  int _acceptedGeneration = 1;
  int _failureCount = 0;
  int _corruptedCount = 0;
  String? _lastError;
  bool _initialized = true;
  int _saveCount = 0;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get hasSavedState => _snapshot != null;

  @override
  int get failureCount => _failureCount;

  @override
  int get corruptedCount => _corruptedCount;

  @override
  String? get lastError => _lastError;

  @override
  int get acceptedGeneration => _acceptedGeneration;

  @override
  SoilStateSnapshot? get loadedSnapshot => _snapshot;

  int get saveCount => _saveCount;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  void setAcceptedGeneration(int generation) {
    _acceptedGeneration = generation;
  }

  @override
  bool queueSave(SoilStateSnapshot snapshot) {
    if (snapshot.worldGeneration != _acceptedGeneration) {
      return false;
    }
    // Round-trip through JSON codec to guarantee exact persistence parity in tests
    final encoded = snapshot.encodeJson();
    _snapshot = SoilStateSnapshot.decodeJson(encoded);
    _saveCount++;
    return true;
  }

  @override
  Future<void> flushPending() async {}

  @override
  Future<void> purgeAndAdvanceGeneration(int nextGeneration) async {
    _acceptedGeneration = nextGeneration;
    clear();
  }

  @override
  void clear() {
    _snapshot = null;
    _failureCount = 0;
    _corruptedCount = 0;
    _lastError = null;
    _saveCount = 0;
  }
}

/// Atomic local-filesystem JSON archive storing `soil_state.json` with `.tmp` write + rename.
class LocalFileSoilStateArchive implements SoilStateArchiveBackend {
  LocalFileSoilStateArchive({
    required Directory directory,
    this.fileName = 'soil_state.json',
    this.simulateWriteFailure = false,
  }) : _directory = directory;

  final Directory _directory;
  final String fileName;
  bool simulateWriteFailure;

  SoilStateSnapshot? _loadedSnapshot;
  SoilStateSnapshot? _pendingSnapshot;
  int _acceptedGeneration = 1;
  int _failureCount = 0;
  int _corruptedCount = 0;
  String? _lastError;
  bool _initialized = false;
  bool _flushScheduled = false;
  int _diskWriteCount = 0;
  Future<void> _activeFlush = Future<void>.value();

  Directory get directory => _directory;
  File get stateFile =>
      File('${_directory.path}${Platform.pathSeparator}$fileName');
  File get tempStateFile =>
      File('${_directory.path}${Platform.pathSeparator}$fileName.tmp');

  @override
  bool get isInitialized => _initialized;

  @override
  bool get hasSavedState => _loadedSnapshot != null;

  @override
  int get failureCount => _failureCount;

  @override
  int get corruptedCount => _corruptedCount;

  @override
  String? get lastError => _lastError;

  @override
  int get acceptedGeneration => _acceptedGeneration;

  @override
  SoilStateSnapshot? get loadedSnapshot => _loadedSnapshot;

  bool get hasPendingWrite => _pendingSnapshot != null;
  int get diskWriteCount => _diskWriteCount;

  @override
  Future<void> initialize() async {
    _loadedSnapshot = null;
    try {
      if (!await _directory.exists()) {
        await _directory.create(recursive: true);
      }
      // Remove orphaned temporary writes left behind by interrupted flushes
      if (await tempStateFile.exists()) {
        try {
          await tempStateFile.delete();
        } catch (_) {}
      }
      if (await stateFile.exists()) {
        final raw = await stateFile.readAsString();
        _loadedSnapshot = SoilStateSnapshot.decodeJson(raw);
      }
    } catch (e) {
      _corruptedCount++;
      _failureCount++;
      _loadedSnapshot = null;
      _lastError = 'Failed hydrating $fileName: $e';
    }
    _initialized = true;
  }

  /// Synchronous variant for deterministic unit tests.
  void initializeSync() {
    _loadedSnapshot = null;
    try {
      if (!_directory.existsSync()) {
        _directory.createSync(recursive: true);
      }
      if (tempStateFile.existsSync()) {
        try {
          tempStateFile.deleteSync();
        } catch (_) {}
      }
      if (stateFile.existsSync()) {
        final raw = stateFile.readAsStringSync();
        _loadedSnapshot = SoilStateSnapshot.decodeJson(raw);
      }
    } catch (e) {
      _corruptedCount++;
      _failureCount++;
      _loadedSnapshot = null;
      _lastError = 'Failed hydrating $fileName sync: $e';
    }
    _initialized = true;
  }

  @override
  void setAcceptedGeneration(int generation) {
    _acceptedGeneration = generation;
  }

  @override
  bool queueSave(SoilStateSnapshot snapshot) {
    if (snapshot.worldGeneration != _acceptedGeneration) {
      return false;
    }
    _pendingSnapshot = snapshot;
    _loadedSnapshot = snapshot;
    _scheduleAsyncFlush();
    return true;
  }

  void _scheduleAsyncFlush() {
    if (_flushScheduled || _pendingSnapshot == null) return;
    _flushScheduled = true;
    _activeFlush = Zone.root.run(() {
      return _activeFlush.then((_) async {
        _flushScheduled = false;
        await _flushSingle();
        if (_pendingSnapshot != null && !simulateWriteFailure) {
          _scheduleAsyncFlush();
        }
      });
    });
  }

  Future<void> _flushSingle() async {
    final snapshot = _pendingSnapshot;
    if (snapshot == null) return;
    if (snapshot.worldGeneration != _acceptedGeneration) {
      _pendingSnapshot = null;
      return;
    }
    try {
      if (!await _directory.exists()) {
        await _directory.create(recursive: true);
      }
      if (simulateWriteFailure) {
        throw const FileSystemException('Simulated soil state write failure');
      }
      final encoded = snapshot.encodeJson();
      await tempStateFile.writeAsString(encoded, flush: true);
      await tempStateFile.rename(stateFile.path);
      if (identical(_pendingSnapshot, snapshot)) {
        _pendingSnapshot = null;
      }
      _diskWriteCount++;
    } catch (e) {
      _failureCount++;
      _lastError = 'Atomic soil state write failed: $e';
      try {
        if (await tempStateFile.exists()) {
          await tempStateFile.delete();
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> flushPending() async {
    while (true) {
      await _activeFlush;
      if (_pendingSnapshot == null) break;
      final beforeFail = _failureCount;
      _activeFlush = _activeFlush.then((_) => _flushSingle());
      await _activeFlush;
      if (_failureCount > beforeFail) break;
    }
  }

  @override
  Future<void> purgeAndAdvanceGeneration(int nextGeneration) async {
    _acceptedGeneration = nextGeneration;
    _pendingSnapshot = null;
    await _activeFlush;
    _pendingSnapshot = null;
    try {
      if (await tempStateFile.exists()) {
        await tempStateFile.delete();
      }
      if (await stateFile.exists()) {
        await stateFile.delete();
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Failed purging persisted soil state: $e';
    }
    clear();
  }

  @override
  void clear() {
    _pendingSnapshot = null;
    _loadedSnapshot = null;
    _failureCount = 0;
    _corruptedCount = 0;
    _lastError = null;
    _diskWriteCount = 0;
  }
}
