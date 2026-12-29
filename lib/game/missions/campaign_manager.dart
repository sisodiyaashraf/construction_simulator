import 'package:flutter/foundation.dart';

import 'campaign_archive.dart';
import 'campaign_config.dart';
import 'campaign_progress.dart';
import 'campaign_state.dart';
import 'mission_archive.dart';
import 'mission_config.dart';
import 'mission_manager.dart';
import 'mission_progress.dart';
import 'mission_registry.dart';
import 'mission_state.dart';
import 'player_wallet.dart';

/// Card projection passed cleanly to mission selection UI widgets.
class MissionSelectionCardData {
  const MissionSelectionCardData({
    required this.config,
    required this.entry,
    required this.status,
    required this.unlockRequirementText,
    required this.isSelected,
  });

  final MissionConfig config;
  final MissionCampaignEntry entry;
  final MissionCardStatus status;
  final String unlockRequirementText;
  final bool isSelected;
}

/// Immutable UI presentation state published to [MissionSelectionOverlayWidget].
class CampaignUiState {
  const CampaignUiState({
    required this.config,
    required this.progress,
    required this.cards,
    required this.isSelectionVisible,
  });

  final CampaignConfig config;
  final CampaignProgressSnapshot progress;
  final List<MissionSelectionCardData> cards;
  final bool isSelectionVisible;

  int get walletBalance => progress.walletBalance;
  int get completedCount => progress.completedCount;
  int get totalMissions => config.totalMissions;
  String get selectedMissionId => progress.selectedMissionId;
}

/// Coordinates campaign unlocks, mission switching, replays, best results,
/// duplication-safe rewards ([PlayerWallet]), and durable campaign archives.
class CampaignManager implements MissionCampaignDelegate {
  CampaignManager({
    CampaignConfig? config,
    MissionArchiveBackend? missionArchiveBackend,
    CampaignArchiveBackend? campaignArchiveBackend,
    MissionManager? missionManager,
    this.onMissionWorldActivated,
  })  : config = config ?? CampaignConfig(),
        _archiveBackend = campaignArchiveBackend ?? MemoryCampaignArchive(),
        _wallet = PlayerWallet(),
        missionManager = missionManager ??
            MissionManager(
              config: (config ?? CampaignConfig()).registry.firstMission,
              archiveBackend: missionArchiveBackend,
            ) {
    _selectedMissionId = this.config.registry.firstMission.missionId;
    _initFreshEntries();
    this.missionManager.attachCampaignDelegate(this);
    uiNotifier = ValueNotifier<CampaignUiState>(_buildUiState());
  }

  final CampaignConfig config;
  CampaignArchiveBackend _archiveBackend;
  final PlayerWallet _wallet;
  final MissionManager missionManager;

  /// Invoked when switching/replaying selects a mission so world repositions
  /// excavator & camera smoothly without erasing saved terrain or deposits.
  void Function(MissionConfig missionConfig)? onMissionWorldActivated;

  final Map<String, MissionCampaignEntry> _entries =
      <String, MissionCampaignEntry>{};
  int _worldGeneration = 1;
  String _selectedMissionId = '';
  bool _isSelectionVisible = false;
  bool _dirty = false;

  late final ValueNotifier<CampaignUiState> uiNotifier;

  CampaignArchiveBackend get archiveBackend => _archiveBackend;
  PlayerWallet get wallet => _wallet;
  @override
  int get walletBalance => _wallet.balance;
  @override
  int get completedMissionCount {
    int count = 0;
    for (final e in _entries.values) {
      if (e.completed) count++;
    }
    return count;
  }

  @override
  int get totalMissionCount => config.totalMissions;
  String get selectedMissionId => _selectedMissionId;
  MissionConfig get selectedMissionConfig =>
      config.registry.getByIdOrFirst(_selectedMissionId);
  bool get isSelectionVisible => _isSelectionVisible;
  bool get isDirty => _dirty || missionManager.isDirty;

  void attachArchiveBackend(CampaignArchiveBackend backend) {
    _archiveBackend = backend;
  }

  void _initFreshEntries() {
    _entries.clear();
    final missions = config.missions;
    for (int i = 0; i < missions.length; i++) {
      final m = missions[i];
      _entries[m.missionId] = MissionCampaignEntry.initial(
        missionId: m.missionId,
        unlocked: true,
      );
    }
  }

  MissionRegistry get _registry => config.registry;

  MissionCampaignEntry entryFor(String missionId) {
    final existing = _entries[missionId];
    if (existing != null) return existing;
    return MissionCampaignEntry.initial(
      missionId: missionId,
      unlocked: _registry.containsId(missionId),
    );
  }

  /// All registered campaign levels are accessible immediately regardless of
  /// prior completions, wallet balance, or stars.
  bool isMissionUnlocked(String missionId) => _registry.containsId(missionId);

  /// Dev helper: Unlocks all campaign missions for testing or dev mode.
  void unlockAllMissions() {
    for (final m in config.missions) {
      final prev = entryFor(m.missionId);
      _entries[m.missionId] = prev.copyWith(unlocked: true);
    }
    _dirty = true;
    _publishUi();
  }

  bool isMissionCompleted(String missionId) =>
      entryFor(missionId).completed;

  @override
  bool isMissionAlreadyCompleted(String missionId) =>
      isMissionCompleted(missionId);

  @override
  bool canStartMission(String missionId) =>
      _registry.containsId(missionId);

  CampaignProgressSnapshot buildSnapshot() {
    return CampaignProgressSnapshot(
      worldGeneration: _worldGeneration,
      selectedMissionId: _selectedMissionId,
      entries: Map<String, MissionCampaignEntry>.unmodifiable(_entries),
      walletBalance: _wallet.balance,
      transactions: _wallet.transactions,
      activeAttemptProgress: missionManager.progress,
    );
  }

  MissionCardStatus cardStatusFor(String missionId) =>
      buildSnapshot().cardStatusFor(missionId);

  CampaignUiState _buildUiState() {
    final snap = buildSnapshot();
    final cards = <MissionSelectionCardData>[
      for (final m in config.missions)
        MissionSelectionCardData(
          config: m,
          entry: entryFor(m.missionId),
          status: snap.cardStatusFor(m.missionId),
          unlockRequirementText: _registry.unlockRequirementLabel(m.missionId),
          isSelected: m.missionId == _selectedMissionId,
        ),
    ];
    return CampaignUiState(
      config: config,
      progress: snap,
      cards: cards,
      isSelectionVisible: _isSelectionVisible,
    );
  }

  void _publishUi() {
    uiNotifier.value = _buildUiState();
  }

  void openSelection() {
    _isSelectionVisible = true;
    missionManager.closeBriefing();
    _publishUi();
  }

  void closeSelection() {
    _isSelectionVisible = false;
    _publishUi();
  }

  /// Selects an unlocked mission, preparing either a fresh/replay attempt or
  /// resuming an active in-progress attempt on the same mission.
  /// Returns `false` if [missionId] is locked or unknown.
  bool selectMission(
    String missionId, {
    bool openBriefingPanel = true,
  }) {
    final targetConfig = _registry.findById(missionId);
    if (targetConfig == null || !isMissionUnlocked(missionId)) {
      return false;
    }

    final currentAttempt = missionManager.progress;
    final sameMission = missionId == _selectedMissionId;
    final sameAttemptInProgress = sameMission &&
        currentAttempt.state == MissionState.active &&
        currentAttempt.missionStarted;

    _selectedMissionId = missionId;
    _isSelectionVisible = false;

    if (sameAttemptInProgress) {
      if (openBriefingPanel) {
        missionManager.openBriefing();
      } else {
        missionManager.closeBriefing();
      }
      _publishUi();
      return true;
    }

    missionManager.loadMissionForAttempt(
      targetConfig,
      worldGeneration: _worldGeneration,
      currentBucketSoilVolume: currentAttempt.bucketSoilVolume,
      openBriefingPanel: openBriefingPanel,
    );

    if (!sameMission) {
      onMissionWorldActivated?.call(targetConfig);
    }

    _dirty = true;
    queueCampaignCheckpoint(force: true);
    missionManager.notifyUiChanged();
    _publishUi();
    return true;
  }

  @override
  void onMissionStarted(MissionConfig startedConfig) {
    final prev = entryFor(startedConfig.missionId);
    if (!prev.unlocked) return;
    _entries[startedConfig.missionId] = prev.copyWith(
      attemptCount: prev.attemptCount + 1,
      replayCount: prev.completed ? prev.replayCount + 1 : prev.replayCount,
    );
    _dirty = true;
    _publishUi();
  }

  int get worldGeneration => _worldGeneration;

  bool hasClaimedRewardedAdBonus(String transactionId) =>
      _wallet.hasTransaction(transactionId);

  /// Grants an optional rewarded-ad bonus once for a completed mission instance.
  /// Completely separate from normal first-completion mission rewards.
  bool grantRewardedAdBonus({
    required String missionId,
    required String transactionId,
    required int amount,
  }) {
    if (missionId.trim().isEmpty ||
        transactionId.trim().isEmpty ||
        amount <= 0) {
      return false;
    }
    final granted = _wallet.grantReward(
      transactionId: transactionId,
      missionId: missionId,
      amount: amount,
      worldGeneration: _worldGeneration,
    );
    if (!granted) return false;
    _dirty = true;
    queueCampaignCheckpoint(force: true);
    _publishUi();
    return true;
  }

  @override
  ({int coinsGranted, String? unlockedNextTitle}) onMissionCompleted(
    MissionConfig completedConfig,
    MissionProgress attemptProgress,
  ) {
    final id = completedConfig.missionId;
    final prev = entryFor(id);

    // 1. Grant first-completion reward once via stable transaction ID
    int coinsGranted = 0;
    if (!prev.rewardClaimed) {
      final awarded = _wallet.grantReward(
        transactionId: PlayerWallet.firstCompletionTransactionId(id),
        missionId: id,
        amount: completedConfig.rewardCoins,
        worldGeneration: _worldGeneration,
      );
      if (awarded) {
        coinsGranted = completedConfig.rewardCoins;
      }
    }

    // 2. Update best result & preserve historical completion
    final nextBest = prev.bestResult.mergeAttempt(
      attemptMaxDepthPx: attemptProgress.maxDepthAchievedPx,
      attemptExcavatedVolume: attemptProgress.excavatedVolume,
      attemptDisposedVolume: attemptProgress.disposedVolume,
      attemptCompleted: true,
    );
    _entries[id] = prev.copyWith(
      unlocked: true,
      completed: true,
      rewardClaimed: true,
      bestResult: nextBest,
    );

    // 3. Unlock next sequential mission once
    String? unlockedNextTitle;
    final nextMission = _registry.nextAfter(id);
    if (nextMission != null) {
      final nextEntry = entryFor(nextMission.missionId);
      if (!nextEntry.unlocked) {
        _entries[nextMission.missionId] = nextEntry.copyWith(unlocked: true);
        unlockedNextTitle = nextMission.title;
      }
    }

    // 4. Record eligible completion for interstitial pacing after normal reward
    //    settlement, deduplicated by completion instance.
    onEligibleMissionCompleted?.call(completionInstanceIdFor(id));

    _dirty = true;
    queueCampaignCheckpoint(force: true);
    _publishUi();
    return (
      coinsGranted: coinsGranted,
      unlockedNextTitle: unlockedNextTitle,
    );
  }

  /// Stable completion-instance ID for the active attempt of [missionId].
  String completionInstanceIdFor(String missionId) {
    final entry = entryFor(missionId);
    return 'complete:$missionId:gen$_worldGeneration:att${entry.attemptCount}';
  }

  @override
  void onActiveProgressUpdated() {
    _dirty = true;
    _publishUi();
  }

  Map<String, dynamic>? Function()? garageStateProvider;
  void Function(Map<String, dynamic>? garageState)? onGarageStateRestored;
  Map<String, dynamic>? Function()? interstitialStateProvider;
  void Function(Map<String, dynamic>? interstitialState)?
      onInterstitialStateRestored;
  void Function(String completionInstanceId)? onEligibleMissionCompleted;

  CampaignSnapshot toSnapshot() => CampaignSnapshot(
        worldGeneration: _worldGeneration,
        campaignId: config.campaignId,
        selectedMissionId: _selectedMissionId,
        walletBalance: _wallet.balance,
        transactions: _wallet.transactions,
        entries: [
          for (final m in config.missions) entryFor(m.missionId),
        ],
        activeAttempt: missionManager.mission.toSnapshot(),
        garageState: garageStateProvider?.call(),
        interstitialState: interstitialStateProvider?.call(),
      );

  @override
  bool queueCampaignCheckpoint({bool force = false}) {
    if (!force && !_dirty && !missionManager.isDirty) return false;
    final saved = _archiveBackend.queueSave(toSnapshot());
    if (saved) {
      _dirty = false;
    }
    return saved;
  }

  Future<void> flushPending() => _archiveBackend.flushPending();

  /// Restores persisted campaign state, or migrates legacy Stage 15.4 Mission 01
  /// saves seamlessly without erasing prior completion or coins.
  void restoreFromArchives({
    required int activeGeneration,
    MissionSnapshot? legacyMissionSnapshot,
    double currentBucketSoilVolume = 0.0,
  }) {
    _worldGeneration = activeGeneration;
    _archiveBackend.setAcceptedGeneration(activeGeneration);
    missionManager.archiveBackend.setAcceptedGeneration(activeGeneration);

    final campaignSnap = _archiveBackend.loadedSnapshot;
    if (campaignSnap != null &&
        campaignSnap.worldGeneration == activeGeneration) {
      _initFreshEntries();
      for (final e in campaignSnap.entries) {
        if (_registry.containsId(e.missionId)) {
          _entries[e.missionId] = e.copyWith(unlocked: true);
        }
      }
      _enforceAllMissionsUnlocked();

      onGarageStateRestored?.call(campaignSnap.garageState);
      onInterstitialStateRestored?.call(campaignSnap.interstitialState);

      _wallet.restore(
        balance: campaignSnap.walletBalance,
        transactions: campaignSnap.transactions,
      );

      final selectedCfg = _registry.getByIdOrFirst(campaignSnap.selectedMissionId);
      _selectedMissionId = selectedCfg.missionId;

      final restoredAttempt = campaignSnap.activeAttempt.missionId ==
              _selectedMissionId
          ? campaignSnap.activeAttempt
          : null;
      missionManager.restoreAttemptSnapshot(
        selectedCfg,
        restoredAttempt,
        activeGeneration: activeGeneration,
        currentBucketSoilVolume: currentBucketSoilVolume,
      );
      _dirty = false;
      missionManager.notifyUiChanged();
      _publishUi();
      return;
    }

    // Legacy Stage 15.4 -> Stage 15.5 migration
    _initFreshEntries();
    onGarageStateRestored?.call(null);
    onInterstitialStateRestored?.call(null);
    _wallet.clear();
    final m1 = _registry.firstMission;
    _selectedMissionId = m1.missionId;

    if (legacyMissionSnapshot != null &&
        legacyMissionSnapshot.worldGeneration == activeGeneration &&
        legacyMissionSnapshot.missionId == m1.missionId) {
      final wasCompleted = legacyMissionSnapshot.state == MissionState.completed;
      final rewardClaimed = legacyMissionSnapshot.rewardClaimed || wasCompleted;
      if (rewardClaimed) {
        final rewardAmount = legacyMissionSnapshot.coinsAwarded > 0
            ? legacyMissionSnapshot.coinsAwarded
            : m1.rewardCoins;
        _wallet.grantReward(
          transactionId: PlayerWallet.firstCompletionTransactionId(m1.missionId),
          missionId: m1.missionId,
          amount: rewardAmount,
          worldGeneration: activeGeneration,
        );
      }
      _entries[m1.missionId] = MissionCampaignEntry(
        missionId: m1.missionId,
        unlocked: true,
        completed: wasCompleted,
        rewardClaimed: rewardClaimed,
        attemptCount: legacyMissionSnapshot.missionStarted ? 1 : 0,
        replayCount: 0,
        bestResult: MissionBestResult(
          maxDepthPx: legacyMissionSnapshot.maxDepthAchievedPx,
          excavatedVolume: legacyMissionSnapshot.excavatedVolume,
          disposedVolume: legacyMissionSnapshot.disposedVolume,
          completed: wasCompleted,
        ),
      );
      if (wasCompleted) {
        final m2 = _registry.nextAfter(m1.missionId);
        if (m2 != null) {
          _entries[m2.missionId] =
              entryFor(m2.missionId).copyWith(unlocked: true);
        }
      }
      missionManager.restoreAttemptSnapshot(
        m1,
        legacyMissionSnapshot,
        activeGeneration: activeGeneration,
        currentBucketSoilVolume: currentBucketSoilVolume,
      );
      _dirty = true;
      queueCampaignCheckpoint(force: true);
    } else {
      missionManager.resetForWorldReset(
        activeGeneration,
        initialConfig: m1,
      );
      _dirty = false;
    }

    missionManager.notifyUiChanged();
    _publishUi();
  }

  void _enforceAllMissionsUnlocked() {
    for (final m in config.missions) {
      final cur = entryFor(m.missionId);
      if (!cur.unlocked) {
        _entries[m.missionId] = cur.copyWith(unlocked: true);
      }
    }
  }

  /// Clears campaign progression, locks Missions 02+, clears wallet & transactions,
  /// and resets active Mission 01 for [nextGeneration].
  void resetForWorldReset(int nextGeneration) {
    _worldGeneration = nextGeneration;
    _wallet.clear();
    _initFreshEntries();
    final first = _registry.firstMission;
    _selectedMissionId = first.missionId;
    _isSelectionVisible = false;
    _dirty = false;
    missionManager.resetForWorldReset(nextGeneration, initialConfig: first);
    _publishUi();
  }

  void dispose() {
    uiNotifier.dispose();
  }
}
