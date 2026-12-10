import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../world/terrain/soil_state_archive.dart';
import 'mission_state.dart';
import 'objectives/construction_objective_state.dart';

/// Versioned atomic snapshot for mission progress, completion, and single reward state.
class MissionSnapshot {
  const MissionSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.worldGeneration,
    required this.missionId,
    required this.state,
    required this.missionStarted,
    required this.excavatedVolume,
    required this.maxDepthAchievedPx,
    required this.creditedBucketSoilVolume,
    required this.disposedVolume,
    required this.rewardClaimed,
    required this.coinsAwarded,
    this.objectiveStates = const <String, ConstructionObjectiveState>{},
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final int worldGeneration;
  final String missionId;
  final MissionState state;
  final bool missionStarted;
  final double excavatedVolume;
  final double maxDepthAchievedPx;
  final double creditedBucketSoilVolume;
  final double disposedVolume;
  final bool rewardClaimed;
  final int coinsAwarded;
  final Map<String, ConstructionObjectiveState> objectiveStates;

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': currentSchemaVersion,
        'world_generation': worldGeneration,
        'mission_id': missionId,
        'state': state.name,
        'mission_started': missionStarted,
        'excavated_volume': excavatedVolume,
        'max_depth_achieved_px': maxDepthAchievedPx,
        'credited_bucket_soil_volume': creditedBucketSoilVolume,
        'disposed_volume': disposedVolume,
        'reward_claimed': rewardClaimed,
        'coins_awarded': coinsAwarded,
        if (objectiveStates.isNotEmpty)
          'objective_states':
              objectiveStates.values.map((s) => s.toJson()).toList(),
      };

  /// Serializes snapshot with a canonical FNV-1a integrity digest.
  String encodeJson() {
    final payload = _corePayloadMap();
    final canonical = jsonEncode(payload);
    final digest = SoilStateSnapshot.computeChecksum(canonical);
    return jsonEncode({
      ...payload,
      'checksum': digest,
    });
  }

  /// Decodes and validates [rawJson], throwing [FormatException] on corruption,
  /// schema mismatch, bad checksum, negative/non-finite numbers, or invalid state.
  static MissionSnapshot decodeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Mission state root must be a JSON object.');
    }

    final version = decoded['schema_version'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported mission schema_version: $version');
    }

    final checksum = decoded['checksum'];
    if (checksum is! String || checksum.isEmpty) {
      throw const FormatException('Missing mission integrity checksum.');
    }
    final unsignedCopy = Map<String, dynamic>.from(decoded)..remove('checksum');
    final expected = SoilStateSnapshot.computeChecksum(jsonEncode(unsignedCopy));
    if (checksum != expected) {
      throw FormatException(
        'Mission checksum mismatch (expected $expected, got $checksum).',
      );
    }

    final gen = decoded['world_generation'];
    if (gen is! int || gen < 1) {
      throw FormatException('Invalid mission world_generation: $gen');
    }

    final rawMissionId = decoded['mission_id'];
    if (rawMissionId is! String || rawMissionId.trim().isEmpty) {
      throw const FormatException('Missing or empty mission_id.');
    }

    final stateName = decoded['state'];
    if (stateName is! String) {
      throw const FormatException('Missing mission state.');
    }
    final parsedState = MissionState.values.firstWhere(
      (s) => s.name == stateName,
      orElse: () => throw FormatException('Invalid mission state: $stateName'),
    );

    final started = decoded['mission_started'];
    final rewardClaimed = decoded['reward_claimed'];
    if (started is! bool || rewardClaimed is! bool) {
      throw const FormatException('Missing boolean mission flags.');
    }

    final rawCoins = decoded['coins_awarded'];
    if (rawCoins is! int || rawCoins < 0) {
      throw FormatException('Invalid coins_awarded: $rawCoins');
    }

    double parseNonNeg(String key) {
      final v = decoded[key];
      if (v is! num) {
        throw FormatException('Missing numeric mission field: $key');
      }
      final d = v.toDouble();
      if (!d.isFinite || d < 0.0) {
        throw FormatException('Invalid negative/non-finite $key: $d');
      }
      return d;
    }

    final excavatedVol = parseNonNeg('excavated_volume');
    final maxDepth = parseNonNeg('max_depth_achieved_px');
    final creditedBucket = parseNonNeg('credited_bucket_soil_volume');
    final disposedVol = parseNonNeg('disposed_volume');

    final rawObjStates = decoded['objective_states'];
    final Map<String, ConstructionObjectiveState> parsedObjStates = {};
    if (rawObjStates is List) {
      for (final item in rawObjStates) {
        if (item is Map<String, dynamic>) {
          final s = ConstructionObjectiveState.fromJson(item);
          parsedObjStates[s.objectiveId] = s;
        }
      }
    }

    return MissionSnapshot(
      schemaVersion: version,
      worldGeneration: gen,
      missionId: rawMissionId.trim(),
      state: parsedState,
      missionStarted: started,
      excavatedVolume: excavatedVol,
      maxDepthAchievedPx: maxDepth,
      creditedBucketSoilVolume: creditedBucket,
      disposedVolume: disposedVol,
      rewardClaimed: rewardClaimed,
      coinsAwarded: rawCoins,
      objectiveStates: parsedObjStates,
    );
  }
}

/// Abstract serialized storage backend for mission progress & completion archives.
abstract class MissionArchiveBackend {
  bool get isInitialized;
  bool get hasSavedState;
  int get acceptedGeneration;
  int get failureCount;
  int get corruptedCount;
  int get staleSaveRejectedCount;
  String? get lastError;
  MissionSnapshot? get loadedSnapshot;

  Future<void> initialize();
  void setAcceptedGeneration(int generation);
  bool queueSave(MissionSnapshot snapshot);
  Future<void> flushPending();
  Future<void> purgeAndAdvanceGeneration(int nextGeneration);
  void clear();
}

/// Resolves `terrain_archive/mission_state.json` via `path_provider` or [overrideDirectory].
Future<LocalFileMissionArchive?> resolveDefaultPersistentMissionArchive({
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
    final archive = LocalFileMissionArchive(directory: archiveDir);
    await archive.initialize();
    return archive;
  } catch (_) {
    return null;
  }
}

/// In-memory [MissionArchiveBackend] for unit tests & ephemeral sessions.
class MemoryMissionArchive implements MissionArchiveBackend {
  MissionSnapshot? _snapshot;
  int _acceptedGeneration = 1;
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
  int get acceptedGeneration => _acceptedGeneration;

  @override
  int get failureCount => _failureCount;

  @override
  int get corruptedCount => _corruptedCount;

  @override
  int get staleSaveRejectedCount => _staleSaveRejectedCount;

  @override
  String? get lastError => _lastError;

  @override
  MissionSnapshot? get loadedSnapshot => _snapshot;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  void setAcceptedGeneration(int generation) {
    _acceptedGeneration = generation;
  }

  @override
  bool queueSave(MissionSnapshot snapshot) {
    if (snapshot.worldGeneration != _acceptedGeneration) {
      _staleSaveRejectedCount++;
      return false;
    }
    _snapshot = MissionSnapshot.decodeJson(snapshot.encodeJson());
    return true;
  }

  @override
  Future<void> flushPending() async {}

  @override
  Future<void> purgeAndAdvanceGeneration(int nextGeneration) async {
    _acceptedGeneration = nextGeneration;
    _snapshot = null;
  }

  @override
  void clear() {
    _snapshot = null;
    _acceptedGeneration = 1;
    _failureCount = 0;
    _corruptedCount = 0;
    _staleSaveRejectedCount = 0;
    _lastError = null;
  }
}

/// Atomic filesystem archive storing `mission_state.json` inside `terrain_archive/`.
class LocalFileMissionArchive implements MissionArchiveBackend {
  LocalFileMissionArchive({
    required Directory directory,
    this.fileName = 'mission_state.json',
    this.simulateWriteFailure = false,
  }) : _directory = directory;

  final Directory _directory;
  final String fileName;
  bool simulateWriteFailure;

  MissionSnapshot? _loadedSnapshot;
  MissionSnapshot? _pendingSnapshot;
  int _acceptedGeneration = 1;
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
  int get acceptedGeneration => _acceptedGeneration;

  @override
  int get failureCount => _failureCount;

  @override
  int get corruptedCount => _corruptedCount;

  @override
  int get staleSaveRejectedCount => _staleSaveRejectedCount;

  @override
  String? get lastError => _lastError;

  @override
  MissionSnapshot? get loadedSnapshot => _loadedSnapshot;

  bool get hasPendingWrite => _pendingSnapshot != null;
  int get diskWriteCount => _diskWriteCount;

  @override
  Future<void> initialize() async {
    _loadedSnapshot = null;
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
        final decoded = MissionSnapshot.decodeJson(raw);
        _loadedSnapshot = decoded;
        _acceptedGeneration = decoded.worldGeneration;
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
  void setAcceptedGeneration(int generation) {
    _acceptedGeneration = generation;
  }

  @override
  bool queueSave(MissionSnapshot snapshot) {
    if (snapshot.worldGeneration != _acceptedGeneration) {
      _staleSaveRejectedCount++;
      return false;
    }
    _pendingSnapshot = snapshot;
    _loadedSnapshot = snapshot;
    _enqueueOp(_flushSingle);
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
        throw const FileSystemException('Simulated mission archive write failure');
      }
      final encoded = snapshot.encodeJson();
      await tempStateFile.writeAsString(encoded, flush: true);
      await tempStateFile.rename(stateFile.path);
      _diskWriteCount++;
      if (identical(_pendingSnapshot, snapshot)) {
        _pendingSnapshot = null;
      }
    } catch (e) {
      _failureCount++;
      _lastError = 'Atomic mission state write failed: $e';
      try {
        if (await tempStateFile.exists()) {
          await tempStateFile.delete();
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> flushPending() => _enqueueOp<void>(_flushSingle);

  @override
  Future<void> purgeAndAdvanceGeneration(int nextGeneration) {
    _acceptedGeneration = nextGeneration;
    _pendingSnapshot = null;
    _loadedSnapshot = null;
    return _enqueueOp<void>(() async {
      _pendingSnapshot = null;
      _loadedSnapshot = null;
      for (final f in [tempStateFile, stateFile]) {
        try {
          if (await f.exists()) {
            await f.delete();
          }
        } catch (e) {
          _failureCount++;
          _lastError = 'Purge mission archive failed: $e';
        }
      }
    });
  }

  @override
  void clear() {
    _pendingSnapshot = null;
    _loadedSnapshot = null;
    _acceptedGeneration = 1;
    _failureCount = 0;
    _corruptedCount = 0;
    _staleSaveRejectedCount = 0;
    _lastError = null;
    _diskWriteCount = 0;
  }
}
