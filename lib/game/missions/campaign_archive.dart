import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../world/terrain/soil_state_archive.dart';
import 'campaign_state.dart';
import 'mission_archive.dart';
import 'player_wallet.dart';

/// Immutable versioned campaign snapshot persisting wallet, unlock states,
/// replay counts, best results, selected mission, and live active attempt.
class CampaignSnapshot {
  const CampaignSnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.worldGeneration,
    required this.campaignId,
    required this.selectedMissionId,
    required this.walletBalance,
    required this.transactions,
    required this.entries,
    required this.activeAttempt,
    this.garageState,
    this.interstitialState,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final int worldGeneration;
  final String campaignId;
  final String selectedMissionId;
  final int walletBalance;
  final List<RewardTransaction> transactions;
  final List<MissionCampaignEntry> entries;
  final MissionSnapshot activeAttempt;
  final Map<String, dynamic>? garageState;
  final Map<String, dynamic>? interstitialState;

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': currentSchemaVersion,
        'world_generation': worldGeneration,
        'campaign_id': campaignId,
        'selected_mission_id': selectedMissionId,
        'wallet': {
          'balance': walletBalance,
          'transactions': [for (final tx in transactions) tx.toJsonMap()],
        },
        'entries': [for (final e in entries) e.toJsonMap()],
        'active_attempt': jsonDecode(activeAttempt.encodeJson())
          ..remove('checksum'),
        if (garageState != null) 'garage': garageState,
        if (interstitialState != null) 'interstitial_state': interstitialState,
      };

  /// Serializes this campaign snapshot with a deterministic FNV-1a integrity digest.
  String encodeJson() {
    final payload = _corePayloadMap();
    final canonical = jsonEncode(payload);
    final digest = SoilStateSnapshot.computeChecksum(canonical);
    return jsonEncode({
      ...payload,
      'checksum': digest,
    });
  }

  /// Decodes and strictly validates persisted campaign JSON, throwing [FormatException]
  /// on schema errors, checksum tampering, negative coins, or corrupted mission entries.
  static CampaignSnapshot decodeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Campaign root must be a JSON object.');
    }

    final version = decoded['schema_version'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported campaign schema_version: $version');
    }

    final checksum = decoded['checksum'];
    if (checksum is! String || checksum.isEmpty) {
      throw const FormatException('Missing campaign integrity checksum.');
    }
    final unsignedCopy = Map<String, dynamic>.from(decoded)..remove('checksum');
    final expected = SoilStateSnapshot.computeChecksum(jsonEncode(unsignedCopy));
    if (checksum != expected) {
      throw FormatException(
        'Campaign checksum mismatch (expected $expected, got $checksum).',
      );
    }

    final gen = decoded['world_generation'];
    if (gen is! int || gen < 1) {
      throw FormatException('Invalid campaign world_generation: $gen');
    }

    final campaignId = decoded['campaign_id'];
    final selectedId = decoded['selected_mission_id'];
    if (campaignId is! String ||
        campaignId.trim().isEmpty ||
        selectedId is! String ||
        selectedId.trim().isEmpty) {
      throw const FormatException('Missing campaign_id or selected_mission_id.');
    }

    final rawWallet = decoded['wallet'];
    if (rawWallet is! Map<String, dynamic>) {
      throw const FormatException('Missing campaign wallet object.');
    }
    final rawBalance = rawWallet['balance'];
    if (rawBalance is! int || rawBalance < 0) {
      throw FormatException('Invalid negative/non-int wallet balance: $rawBalance');
    }
    final rawTxs = rawWallet['transactions'];
    if (rawTxs is! List) {
      throw const FormatException('Missing wallet transactions list.');
    }
    final txs = <RewardTransaction>[];
    final seenTxIds = <String>{};
    int ledgerSum = 0;
    for (int i = 0; i < rawTxs.length; i++) {
      final item = rawTxs[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('Wallet transaction $i is not a JSON object.');
      }
      final parsedTx = RewardTransaction.fromJsonMap(item);
      if (!seenTxIds.add(parsedTx.transactionId)) {
        throw FormatException(
          'Duplicate transaction_id: ${parsedTx.transactionId}',
        );
      }
      ledgerSum += parsedTx.amount;
      txs.add(parsedTx);
    }
    if (rawBalance < ledgerSum) {
      throw FormatException(
        'Wallet balance ($rawBalance) below transaction ledger sum ($ledgerSum).',
      );
    }

    final rawEntries = decoded['entries'];
    if (rawEntries is! List || rawEntries.isEmpty) {
      throw const FormatException('Missing or empty campaign entries list.');
    }
    final entries = <MissionCampaignEntry>[];
    final seenMissionIds = <String>{};
    for (int i = 0; i < rawEntries.length; i++) {
      final item = rawEntries[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('Campaign entry $i is not a JSON object.');
      }
      final parsedEntry = MissionCampaignEntry.fromJsonMap(item);
      if (!seenMissionIds.add(parsedEntry.missionId)) {
        throw FormatException('Duplicate entry mission_id: ${parsedEntry.missionId}');
      }
      entries.add(parsedEntry);
    }

    final rawAttempt = decoded['active_attempt'];
    if (rawAttempt is! Map<String, dynamic>) {
      throw const FormatException('Missing active_attempt object.');
    }
    final attemptCopy = Map<String, dynamic>.from(rawAttempt);
    final attemptDigest =
        SoilStateSnapshot.computeChecksum(jsonEncode(attemptCopy));
    final attemptSnapshot = MissionSnapshot.decodeJson(
      jsonEncode({...attemptCopy, 'checksum': attemptDigest}),
    );

    if (attemptSnapshot.worldGeneration != gen) {
      throw FormatException(
        'Campaign attempt generation (${attemptSnapshot.worldGeneration}) != campaign ($gen).',
      );
    }

    final rawGarage = decoded['garage'];
    final garageMap = rawGarage is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawGarage)
        : null;

    final rawInterstitial = decoded['interstitial_state'];
    final interstitialMap = rawInterstitial is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawInterstitial)
        : null;

    return CampaignSnapshot(
      schemaVersion: version,
      worldGeneration: gen,
      campaignId: campaignId.trim(),
      selectedMissionId: selectedId.trim(),
      walletBalance: rawBalance,
      transactions: List<RewardTransaction>.unmodifiable(txs),
      entries: List<MissionCampaignEntry>.unmodifiable(entries),
      activeAttempt: attemptSnapshot,
      garageState: garageMap,
      interstitialState: interstitialMap,
    );
  }
}

/// Abstract serialized storage backend for campaign & wallet progression.
abstract class CampaignArchiveBackend {
  bool get isInitialized;
  bool get hasSavedState;
  int get acceptedGeneration;
  int get failureCount;
  int get corruptedCount;
  int get staleSaveRejectedCount;
  String? get lastError;
  CampaignSnapshot? get loadedSnapshot;

  Future<void> initialize();
  void setAcceptedGeneration(int generation);
  bool queueSave(CampaignSnapshot snapshot);
  Future<void> flushPending();
  Future<void> purgeAndAdvanceGeneration(int nextGeneration);
  void clear();
}

/// Resolves `terrain_archive/campaign_state.json` via `path_provider` or [overrideDirectory].
Future<LocalFileCampaignArchive?> resolveDefaultPersistentCampaignArchive({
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
    final archive = LocalFileCampaignArchive(directory: archiveDir);
    await archive.initialize();
    return archive;
  } catch (_) {
    return null;
  }
}

/// In-memory [CampaignArchiveBackend] for unit tests & ephemeral sessions.
class MemoryCampaignArchive implements CampaignArchiveBackend {
  CampaignSnapshot? _snapshot;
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
  CampaignSnapshot? get loadedSnapshot => _snapshot;

  @override
  Future<void> initialize() async {
    _initialized = true;
  }

  @override
  void setAcceptedGeneration(int generation) {
    _acceptedGeneration = generation;
  }

  @override
  bool queueSave(CampaignSnapshot snapshot) {
    if (snapshot.worldGeneration != _acceptedGeneration) {
      _staleSaveRejectedCount++;
      return false;
    }
    _snapshot = CampaignSnapshot.decodeJson(snapshot.encodeJson());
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

/// Atomic filesystem archive storing `campaign_state.json` inside `terrain_archive/`.
class LocalFileCampaignArchive implements CampaignArchiveBackend {
  LocalFileCampaignArchive({
    required Directory directory,
    this.fileName = 'campaign_state.json',
    this.simulateWriteFailure = false,
  }) : _directory = directory;

  final Directory _directory;
  final String fileName;
  bool simulateWriteFailure;

  CampaignSnapshot? _loadedSnapshot;
  CampaignSnapshot? _pendingSnapshot;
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
  CampaignSnapshot? get loadedSnapshot => _loadedSnapshot;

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
        final decoded = CampaignSnapshot.decodeJson(raw);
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
  bool queueSave(CampaignSnapshot snapshot) {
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
        throw const FileSystemException(
          'Simulated campaign archive write failure',
        );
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
      _lastError = 'Atomic campaign state write failed: $e';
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
          _lastError = 'Purge campaign archive failed: $e';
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
