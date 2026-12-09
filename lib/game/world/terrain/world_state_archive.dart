import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../core/constants/game_constants.dart';
import 'soil_state_archive.dart';

/// Lifecycle phase of the world-state transaction marker.
enum WorldStatePhase {
  ready,
  resetting,
}

/// Immutable versioned world-position & generational reset marker snapshot.
///
/// Tracks [generation] so pre-reset async saves cannot overwrite a committed
/// reset, and [phase] so interrupted resets complete deterministically on startup.
class WorldStateSnapshot {
  const WorldStateSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.generation,
    this.phase = WorldStatePhase.ready,
    required this.excavatorWorldX,
    this.excavatorGroundY = GameConstants.groundSurfaceY,
    required this.cameraX,
    this.cameraFollowEnabled = true,
  });

  factory WorldStateSnapshot.initial({int generation = 1}) => WorldStateSnapshot(
        generation: generation,
        phase: WorldStatePhase.ready,
        excavatorWorldX: GameConstants.defaultExcavatorX,
        excavatorGroundY: GameConstants.groundSurfaceY,
        cameraX: 0.0,
        cameraFollowEnabled: true,
      );

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final int generation;
  final WorldStatePhase phase;
  final double excavatorWorldX;
  final double excavatorGroundY;
  final double cameraX;
  final bool cameraFollowEnabled;

  /// Validates that numeric coordinates are finite and within world limits.
  static bool areCoordinatesReasonable({
    required double worldX,
    required double groundY,
    required double cameraX,
  }) {
    if (!worldX.isFinite || !groundY.isFinite || !cameraX.isFinite) {
      return false;
    }
    if (worldX < GameConstants.worldMinX || worldX > GameConstants.worldMaxX) {
      return false;
    }
    if (cameraX < GameConstants.cameraMinX ||
        cameraX > GameConstants.cameraMaxX) {
      return false;
    }
    if (groundY < GameConstants.groundSurfaceY - 400.0 ||
        groundY > GameConstants.groundSurfaceY + 600.0) {
      return false;
    }
    return true;
  }

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': currentSchemaVersion,
        'generation': generation,
        'phase': phase.name,
        'excavator': {
          'world_x': excavatorWorldX,
          'ground_y': excavatorGroundY,
        },
        'camera': {
          'x': cameraX,
          'follow_enabled': cameraFollowEnabled,
        },
      };

  /// Serializes this snapshot with an FNV-1a integrity digest.
  String encodeJson() {
    final payload = _corePayloadMap();
    final canonical = jsonEncode(payload);
    final digest = SoilStateSnapshot.computeChecksum(canonical);
    return jsonEncode({
      ...payload,
      'checksum': digest,
    });
  }

  /// Decodes and strictly validates world state JSON, rejecting tampered or
  /// out-of-range position data with [FormatException].
  static WorldStateSnapshot decodeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('World state root must be a JSON object.');
    }

    final version = decoded['schema_version'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported world_state schema_version: $version');
    }

    final checksum = decoded['checksum'];
    if (checksum is! String || checksum.isEmpty) {
      throw const FormatException('Missing world state integrity checksum.');
    }
    final unsignedCopy = Map<String, dynamic>.from(decoded)..remove('checksum');
    final expected =
        SoilStateSnapshot.computeChecksum(jsonEncode(unsignedCopy));
    if (checksum != expected) {
      throw FormatException(
        'World state checksum mismatch (expected $expected, got $checksum).',
      );
    }

    final gen = decoded['generation'];
    if (gen is! int || gen < 1) {
      throw FormatException('Invalid world generation: $gen');
    }

    final phaseName = decoded['phase'] as String? ?? WorldStatePhase.ready.name;
    final phase = WorldStatePhase.values.firstWhere(
      (p) => p.name == phaseName,
      orElse: () => throw FormatException('Invalid world phase: $phaseName'),
    );

    final rawEx = decoded['excavator'];
    final rawCam = decoded['camera'];
    if (rawEx is! Map<String, dynamic> || rawCam is! Map<String, dynamic>) {
      throw const FormatException('Missing excavator or camera object.');
    }

    final rawWorldX = rawEx['world_x'];
    final rawGroundY = rawEx['ground_y'];
    final rawCamX = rawCam['x'];
    if (rawWorldX is! num || rawGroundY is! num || rawCamX is! num) {
      throw const FormatException('Missing numeric excavator/camera position.');
    }

    final worldX = rawWorldX.toDouble();
    final groundY = rawGroundY.toDouble();
    final camX = rawCamX.toDouble();
    if (!areCoordinatesReasonable(
      worldX: worldX,
      groundY: groundY,
      cameraX: camX,
    )) {
      throw FormatException(
        'Invalid out-of-bounds world coordinates (x=$worldX, y=$groundY, cam=$camX).',
      );
    }

    final followEnabled = rawCam['follow_enabled'] as bool? ?? true;

    return WorldStateSnapshot(
      schemaVersion: version,
      generation: gen,
      phase: phase,
      excavatorWorldX: worldX,
      excavatorGroundY: groundY,
      cameraX: camX,
      cameraFollowEnabled: followEnabled,
    );
  }
}

/// Abstract serialized storage backend for world position and generational reset state.
abstract class WorldStateArchiveBackend {
  bool get isInitialized;
  bool get hasSavedState;
  bool get requiresResetRecovery;
  int get activeGeneration;
  int get failureCount;
  int get corruptedCount;
  int get staleSaveRejectedCount;
  String? get lastError;
  WorldStateSnapshot? get loadedSnapshot;

  Future<void> initialize();

  /// Queues a position save if [snapshot.generation] matches [activeGeneration].
  /// Stale saves from older generations are fenced off and discarded.
  bool queueSave(WorldStateSnapshot snapshot);

  /// Stage 1 of two-phase reset: durably marks reset intent (`phase: resetting`).
  /// Must fail safely without altering previous world files if write fails.
  Future<bool> beginResetTransaction();

  /// Stage 2 of two-phase reset: finalizes clean world state at next generation.
  Future<bool> commitResetTransaction();

  Future<void> flushPending();
  void clear();
}

/// Resolves `terrain_archive/world_state.json` using `path_provider`.
/// Returns `null` safely when platform path channels are unavailable.
Future<LocalFileWorldStateArchive?> resolveDefaultPersistentWorldStateArchive({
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
    final archive = LocalFileWorldStateArchive(directory: archiveDir);
    await archive.initialize();
    return archive;
  } catch (_) {
    return null;
  }
}

/// In-memory [WorldStateArchiveBackend] for ephemeral worlds and unit tests.
class MemoryWorldStateArchive implements WorldStateArchiveBackend {
  WorldStateSnapshot? _snapshot;
  int _activeGeneration = 1;
  bool _resetting = false;
  int _failureCount = 0;
  int _corruptedCount = 0;
  int _staleSaveRejectedCount = 0;
  String? _lastError;
  bool _initialized = true;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get hasSavedState => _snapshot != null;

  @override
  bool get requiresResetRecovery => _resetting;

  @override
  int get activeGeneration => _activeGeneration;

  @override
  int get failureCount => _failureCount;

  @override
  int get corruptedCount => _corruptedCount;

  @override
  int get staleSaveRejectedCount => _staleSaveRejectedCount;

  @override
  String? get lastError => _lastError;

  @override
  WorldStateSnapshot? get loadedSnapshot => _snapshot;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  bool queueSave(WorldStateSnapshot snapshot) {
    if (_resetting || snapshot.generation != _activeGeneration) {
      _staleSaveRejectedCount++;
      return false;
    }
    final encoded = snapshot.encodeJson();
    _snapshot = WorldStateSnapshot.decodeJson(encoded);
    return true;
  }

  @override
  Future<bool> beginResetTransaction() async {
    _resetting = true;
    _activeGeneration++;
    _snapshot = WorldStateSnapshot(
      generation: _activeGeneration,
      phase: WorldStatePhase.resetting,
      excavatorWorldX: GameConstants.defaultExcavatorX,
      excavatorGroundY: GameConstants.groundSurfaceY,
      cameraX: 0.0,
    );
    return true;
  }

  @override
  Future<bool> commitResetTransaction() async {
    _resetting = false;
    _snapshot = WorldStateSnapshot.initial(generation: _activeGeneration);
    return true;
  }

  @override
  Future<void> flushPending() async {}

  @override
  void clear() {
    _snapshot = null;
    _activeGeneration = 1;
    _resetting = false;
    _failureCount = 0;
    _corruptedCount = 0;
    _staleSaveRejectedCount = 0;
    _lastError = null;
  }
}

/// Atomic local-filesystem JSON archive for `world_state.json` supporting
/// serialized queued writes, two-phase reset transactions, and crash recovery.
class LocalFileWorldStateArchive implements WorldStateArchiveBackend {
  LocalFileWorldStateArchive({
    required Directory directory,
    this.fileName = 'world_state.json',
    this.simulateWriteFailure = false,
  }) : _directory = directory;

  final Directory _directory;
  final String fileName;
  bool simulateWriteFailure;

  WorldStateSnapshot? _loadedSnapshot;
  WorldStateSnapshot? _pendingSnapshot;
  int _activeGeneration = 1;
  bool _requiresResetRecovery = false;
  int _failureCount = 0;
  int _corruptedCount = 0;
  int _staleSaveRejectedCount = 0;
  String? _lastError;
  bool _initialized = false;
  int _diskWriteCount = 0;
  Future<void>? _serialOp;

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
  bool get requiresResetRecovery => _requiresResetRecovery;

  @override
  int get activeGeneration => _activeGeneration;

  @override
  int get failureCount => _failureCount;

  @override
  int get corruptedCount => _corruptedCount;

  @override
  int get staleSaveRejectedCount => _staleSaveRejectedCount;

  @override
  String? get lastError => _lastError;

  @override
  WorldStateSnapshot? get loadedSnapshot => _loadedSnapshot;

  bool get hasPendingWrite => _pendingSnapshot != null;
  int get diskWriteCount => _diskWriteCount;

  @override
  Future<void> initialize() async {
    _loadedSnapshot = null;
    _requiresResetRecovery = false;
    try {
      if (!await _directory.exists()) {
        await _directory.create(recursive: true);
      }
      if (await tempStateFile.exists()) {
        try {
          await tempStateFile.delete();
        } catch (_) {}
      }
      if (await stateFile.exists()) {
        final raw = await stateFile.readAsString();
        final decoded = WorldStateSnapshot.decodeJson(raw);
        _activeGeneration = decoded.generation;
        if (decoded.phase == WorldStatePhase.resetting) {
          // Prior reset transaction was committed before process termination.
          _requiresResetRecovery = true;
          _loadedSnapshot = null;
        } else {
          _loadedSnapshot = decoded;
        }
      }
    } catch (e) {
      _corruptedCount++;
      _failureCount++;
      _loadedSnapshot = null;
      _lastError = 'Failed hydrating $fileName: $e';
    }
    _initialized = true;
  }

  @override
  bool queueSave(WorldStateSnapshot snapshot) {
    if (_requiresResetRecovery || snapshot.generation != _activeGeneration) {
      _staleSaveRejectedCount++;
      return false;
    }
    _pendingSnapshot = snapshot;
    _loadedSnapshot = snapshot;
    _enqueueWrite(_flushPendingSnapshot);
    return true;
  }

  Future<T> _enqueueOp<T>(Future<T> Function() action) {
    return Zone.root.run(() {
      final previous = _serialOp;
      final next = previous == null
          ? Future<T>.sync(action)
          : previous.then((_) => action());
      _serialOp = next.then((_) {}, onError: (_) {});
      return next;
    });
  }

  void _enqueueWrite(Future<void> Function() action) {
    unawaited(_enqueueOp(action));
  }

  Future<void> _atomicWriteSnapshot(WorldStateSnapshot snapshot) async {
    if (!await _directory.exists()) {
      await _directory.create(recursive: true);
    }
    if (simulateWriteFailure) {
      throw const FileSystemException('Simulated world state write failure');
    }
    final encoded = snapshot.encodeJson();
    await tempStateFile.writeAsString(encoded, flush: true);
    await tempStateFile.rename(stateFile.path);
    _diskWriteCount++;
  }

  Future<void> _flushPendingSnapshot() async {
    final snapshot = _pendingSnapshot;
    if (snapshot == null) return;
    if (_requiresResetRecovery || snapshot.generation != _activeGeneration) {
      _pendingSnapshot = null;
      return;
    }
    try {
      await _atomicWriteSnapshot(snapshot);
      if (identical(_pendingSnapshot, snapshot)) {
        _pendingSnapshot = null;
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Atomic world state write failed: $e';
      try {
        if (await tempStateFile.exists()) {
          await tempStateFile.delete();
        }
      } catch (_) {}
    }
  }

  @override
  Future<bool> beginResetTransaction() {
    return _enqueueOp<bool>(() async {
      final previousGeneration = _activeGeneration;
      final previousRecovery = _requiresResetRecovery;
      final nextGen = _activeGeneration + 1;
      final marker = WorldStateSnapshot(
        generation: nextGen,
        phase: WorldStatePhase.resetting,
        excavatorWorldX: GameConstants.defaultExcavatorX,
        excavatorGroundY: GameConstants.groundSurfaceY,
        cameraX: 0.0,
      );
      try {
        // Bump generation + recovery flag inside serialized lock before writing marker
        _pendingSnapshot = null;
        await _atomicWriteSnapshot(marker);
        _activeGeneration = nextGen;
        _requiresResetRecovery = true;
        return true;
      } catch (e) {
        _activeGeneration = previousGeneration;
        _requiresResetRecovery = previousRecovery;
        _failureCount++;
        _lastError = 'Reset transaction staging failed: $e';
        try {
          if (await tempStateFile.exists()) {
            await tempStateFile.delete();
          }
        } catch (_) {}
        return false;
      }
    });
  }

  @override
  Future<bool> commitResetTransaction() {
    return _enqueueOp<bool>(() async {
      final committed = WorldStateSnapshot.initial(generation: _activeGeneration);
      try {
        _pendingSnapshot = null;
        await _atomicWriteSnapshot(committed);
        _requiresResetRecovery = false;
        _loadedSnapshot = committed;
        return true;
      } catch (e) {
        _failureCount++;
        _lastError = 'Reset transaction commit failed: $e';
        try {
          if (await tempStateFile.exists()) {
            await tempStateFile.delete();
          }
        } catch (_) {}
        return false;
      }
    });
  }

  @override
  Future<void> flushPending() => _enqueueOp<void>(_flushPendingSnapshot);

  @override
  void clear() {
    _pendingSnapshot = null;
    _loadedSnapshot = null;
    _activeGeneration = 1;
    _requiresResetRecovery = false;
    _failureCount = 0;
    _corruptedCount = 0;
    _staleSaveRejectedCount = 0;
    _lastError = null;
    _diskWriteCount = 0;
  }
}
