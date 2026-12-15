import 'package:flutter/foundation.dart';

import '../world/terrain/terrain_component.dart';
import 'excavation_mission.dart';
import 'mission_archive.dart';
import 'mission_config.dart';
import 'mission_progress.dart';
import 'mission_state.dart';

/// Optional campaign coordinator contract attached to [MissionManager] so
/// unlock checks, replay tracking, and persistent wallet rewards stay decoupled.
abstract class MissionCampaignDelegate {
  int get walletBalance;
  int get completedMissionCount;
  int get totalMissionCount;
  bool canStartMission(String missionId);
  bool isMissionAlreadyCompleted(String missionId);
  void onMissionStarted(MissionConfig config);
  ({int coinsGranted, String? unlockedNextTitle}) onMissionCompleted(
    MissionConfig config,
    MissionProgress progress,
  );
  void onActiveProgressUpdated();
  bool queueCampaignCheckpoint({bool force = false});
}

/// Immutable UI presentation state published to mission HUD, briefing, and completion overlays.
class MissionUiState {
  const MissionUiState({
    required this.config,
    required this.progress,
    required this.isBriefingVisible,
    required this.isCompletionModalVisible,
    required this.isHudCollapsed,
    this.customObjectiveRatio,
    this.walletBalance = 0,
    this.completedMissions = 0,
    this.totalMissions = 1,
    this.isReplayAttempt = false,
    this.lastCompletionCoinsGranted = 0,
    this.unlockedNextMissionTitle,
  });

  final MissionConfig config;
  final MissionProgress progress;
  final bool isBriefingVisible;
  final bool isCompletionModalVisible;
  final bool isHudCollapsed;
  final double? customObjectiveRatio;
  final int walletBalance;
  final int completedMissions;
  final int totalMissions;
  final bool isReplayAttempt;
  final int lastCompletionCoinsGranted;
  final String? unlockedNextMissionTitle;

  MissionState get state => progress.state;
  MissionCompletionStatus get completionStatus => progress.completionStatus;
  int get totalCoins => walletBalance > 0 ? walletBalance : progress.coinsAwarded;
  int get overallPercent => progress.overallProgressPercent(
        config,
        customObjectiveRatio: customObjectiveRatio,
      );
  double get overallProgress => progress.overallProgress(
        config,
        customObjectiveRatio: customObjectiveRatio,
      );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MissionUiState &&
        other.config.missionId == config.missionId &&
        other.progress.worldGeneration == progress.worldGeneration &&
        other.progress.state == progress.state &&
        other.progress.missionStarted == progress.missionStarted &&
        (other.progress.excavatedVolume - progress.excavatedVolume).abs() < 0.05 &&
        (other.progress.currentDepthPx - progress.currentDepthPx).abs() < 0.1 &&
        (other.progress.maxDepthAchievedPx - progress.maxDepthAchievedPx).abs() < 0.05 &&
        (other.progress.disposedVolume - progress.disposedVolume).abs() < 0.05 &&
        (other.progress.creditedBucketSoilVolume - progress.creditedBucketSoilVolume).abs() < 0.05 &&
        other.progress.rewardClaimed == progress.rewardClaimed &&
        other.progress.coinsAwarded == progress.coinsAwarded &&
        other.isBriefingVisible == isBriefingVisible &&
        other.isCompletionModalVisible == isCompletionModalVisible &&
        other.isHudCollapsed == isHudCollapsed &&
        ((other.customObjectiveRatio ?? -1.0) - (customObjectiveRatio ?? -1.0))
                .abs() <
            0.002 &&
        other.walletBalance == walletBalance &&
        other.completedMissions == completedMissions &&
        other.totalMissions == totalMissions &&
        other.isReplayAttempt == isReplayAttempt &&
        other.lastCompletionCoinsGranted == lastCompletionCoinsGranted &&
        other.unlockedNextMissionTitle == unlockedNextMissionTitle;
  }

  @override
  int get hashCode => Object.hash(
        config.missionId,
        progress.worldGeneration,
        progress.state,
        progress.missionStarted,
        progress.excavatedVolume.round(),
        progress.maxDepthAchievedPx.round(),
        progress.disposedVolume.round(),
        progress.coinsAwarded,
        isBriefingVisible,
        isCompletionModalVisible,
        isHudCollapsed,
        walletBalance,
        completedMissions,
        totalMissions,
        isReplayAttempt,
        lastCompletionCoinsGranted,
        unlockedNextMissionTitle,
      );
}

/// Coordinates the active [ExcavationMission], atomic [MissionArchiveBackend],
/// optional campaign progression delegate, and reactive [uiNotifier] updates.
class MissionManager {
  MissionManager({
    MissionConfig? config,
    MissionArchiveBackend? archiveBackend,
  })  : _archiveBackend = archiveBackend ?? MemoryMissionArchive(),
        _mission = ExcavationMission(
          config: config ?? MissionConfig.mission01Foundation(),
        ) {
    uiNotifier = ValueNotifier<MissionUiState>(_buildUiState());
  }

  MissionArchiveBackend _archiveBackend;
  ExcavationMission _mission;
  MissionCampaignDelegate? _campaignDelegate;

  late final ValueNotifier<MissionUiState> uiNotifier;
  bool _isBriefingVisible = true;
  bool _isCompletionModalDismissed = false;
  bool _isHudCollapsed = false;
  int _lastCompletionCoinsGranted = 0;
  String? _unlockedNextMissionTitle;

  MissionConfig get config => _mission.config;
  MissionArchiveBackend get archiveBackend => _archiveBackend;
  ExcavationMission get mission => _mission;
  MissionProgress get progress => _mission.progress;
  bool get isDirty => _mission.isDirty;
  bool get isBriefingVisible => _isBriefingVisible;
  bool get isCompletionModalVisible =>
      _mission.progress.state == MissionState.completed &&
      !_isCompletionModalDismissed;
  bool get isHudCollapsed => _isHudCollapsed;

  void attachArchiveBackend(MissionArchiveBackend backend) {
    _archiveBackend = backend;
  }

  void attachCampaignDelegate(MissionCampaignDelegate delegate) {
    _campaignDelegate = delegate;
    _publishUi(force: true);
  }

  MissionUiState _buildUiState() {
    final campaign = _campaignDelegate;
    final currentCfg = _mission.config;
    return MissionUiState(
      config: currentCfg,
      progress: _mission.progress,
      isBriefingVisible: _isBriefingVisible,
      isCompletionModalVisible: isCompletionModalVisible,
      isHudCollapsed: _isHudCollapsed,
      customObjectiveRatio: (currentCfg.customObjectives != null &&
              currentCfg.customObjectives!.isNotEmpty)
          ? _mission.objectiveTracker.overallProgressRatio
          : null,
      walletBalance: campaign?.walletBalance ?? _mission.progress.coinsAwarded,
      completedMissions: campaign?.completedMissionCount ??
          (_mission.progress.state == MissionState.completed ? 1 : 0),
      totalMissions: campaign?.totalMissionCount ?? 1,
      isReplayAttempt: campaign?.isMissionAlreadyCompleted(currentCfg.missionId) ??
          false,
      lastCompletionCoinsGranted: _lastCompletionCoinsGranted,
      unlockedNextMissionTitle: _unlockedNextMissionTitle,
    );
  }

  void _publishUi({bool force = false}) {
    final next = _buildUiState();
    if (force || uiNotifier.value != next) {
      uiNotifier.value = next;
    }
  }

  /// Refreshes HUD/briefing UI manually (e.g. after wallet or campaign changes).
  void notifyUiChanged() {
    _publishUi(force: true);
  }

  /// Switches the active mission instance to [targetConfig] while starting a clean
  /// attempt at [worldGeneration].
  void loadMissionForAttempt(
    MissionConfig targetConfig, {
    required int worldGeneration,
    double currentBucketSoilVolume = 0.0,
    bool openBriefingPanel = true,
  }) {
    _mission = ExcavationMission(
      config: targetConfig,
      worldGeneration: worldGeneration,
    );
    _mission.resetForGeneration(
      worldGeneration,
      bucketSoilVolume: currentBucketSoilVolume,
    );
    _isBriefingVisible = openBriefingPanel;
    _isCompletionModalDismissed = false;
    _lastCompletionCoinsGranted = 0;
    _unlockedNextMissionTitle = null;
    _publishUi(force: true);
  }

  /// Restores an already-configured [targetConfig] attempt from persisted [snapshot].
  bool restoreAttemptSnapshot(
    MissionConfig targetConfig,
    MissionSnapshot? snapshot, {
    required int activeGeneration,
    double currentBucketSoilVolume = 0.0,
  }) {
    _mission = ExcavationMission(
      config: targetConfig,
      worldGeneration: activeGeneration,
    );
    final restored = _mission.restoreFromSnapshot(
      snapshot,
      activeGeneration: activeGeneration,
      currentBucketSoilVolume: currentBucketSoilVolume,
    );
    if (restored) {
      _isBriefingVisible = _mission.progress.state == MissionState.briefing &&
          !_mission.progress.missionStarted;
      _isCompletionModalDismissed =
          _mission.progress.state == MissionState.completed;
      _lastCompletionCoinsGranted = _mission.progress.coinsAwarded;
    } else {
      _isBriefingVisible = true;
      _isCompletionModalDismissed = false;
      _lastCompletionCoinsGranted = 0;
    }
    _unlockedNextMissionTitle = null;
    _publishUi(force: true);
    return restored;
  }

  /// Hydrates mission progress from [archiveBackend] matching [activeGeneration].
  void restoreFromArchive({
    required int activeGeneration,
    double currentBucketSoilVolume = 0.0,
  }) {
    _archiveBackend.setAcceptedGeneration(activeGeneration);
    restoreAttemptSnapshot(
      _mission.config,
      _archiveBackend.loadedSnapshot,
      activeGeneration: activeGeneration,
      currentBucketSoilVolume: currentBucketSoilVolume,
    );
  }

  /// Opens/revisits the mission briefing without altering active progress.
  void openBriefing() {
    _isBriefingVisible = true;
    _publishUi(force: true);
  }

  /// Closes the mission briefing card without resetting mission progress.
  void closeBriefing() {
    _isBriefingVisible = false;
    _publishUi(force: true);
  }

  /// Transitions the active mission from briefing to active if unlocked, closes
  /// briefing, notifies campaign attempt counters, and checkpoints immediately.
  bool startMission() {
    if (_campaignDelegate != null &&
        !_campaignDelegate!.canStartMission(_mission.config.missionId)) {
      return false;
    }
    final transitioned = _mission.startMission();
    _isBriefingVisible = false;
    if (transitioned) {
      _campaignDelegate?.onMissionStarted(_mission.config);
      queueCheckpoint(force: true);
    }
    _publishUi(force: true);
    return transitioned;
  }

  void dismissCompletionModal() {
    _isCompletionModalDismissed = true;
    _publishUi(force: true);
  }

  void reopenCompletionModal() {
    if (_mission.progress.state == MissionState.completed) {
      _isCompletionModalDismissed = false;
      _publishUi(force: true);
    }
  }

  void toggleHudCollapsed() {
    _isHudCollapsed = !_isHudCollapsed;
    _publishUi(force: true);
  }

  void setHudCollapsed(bool collapsed) {
    if (_isHudCollapsed != collapsed) {
      _isHudCollapsed = collapsed;
      _publishUi(force: true);
    }
  }

  void updateLiveObservations({
    required double bucketSoilVolume,
    required double? bucketTipWorldX,
    required double? terrainDepthAtTipPx,
  }) {
    _mission.updateLiveObservations(
      bucketSoilVolume: bucketSoilVolume,
      bucketTipWorldX: bucketTipWorldX,
      terrainDepthAtTipPx: terrainDepthAtTipPx,
    );
    _publishUi();
  }

  void _handleCompletionTransitionIfNeeded(MissionState prevState) {
    if (_mission.progress.state != MissionState.completed ||
        prevState == MissionState.completed) {
      return;
    }
    _isCompletionModalDismissed = false;
    final campaign = _campaignDelegate;
    if (campaign != null) {
      final outcome = campaign.onMissionCompleted(
        _mission.config,
        _mission.progress,
      );
      _lastCompletionCoinsGranted = outcome.coinsGranted;
      _unlockedNextMissionTitle = outcome.unlockedNextTitle;
      if (outcome.coinsGranted == 0 && _mission.progress.coinsAwarded > 0) {
        // Replay does not grant a second reward in attempt summary either.
        _mission.restoreFromSnapshot(
          _mission.toSnapshot(),
          activeGeneration: _mission.progress.worldGeneration,
          currentBucketSoilVolume: _mission.progress.bucketSoilVolume,
        );
      }
    } else {
      _lastCompletionCoinsGranted = _mission.progress.coinsAwarded;
      _unlockedNextMissionTitle = null;
    }
    queueCheckpoint(force: true);
  }

  double recordDig(
    TerrainDigResult digResult, {
    double? collectedVolume,
    double? bucketCurrentVolumeAfterCollect,
  }) {
    final prevState = _mission.progress.state;
    final credited = _mission.recordDig(
      digResult,
      collectedVolume: collectedVolume,
      bucketCurrentVolumeAfterCollect: bucketCurrentVolumeAfterCollect,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (credited > 0.0 || _mission.isDirty) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return credited;
  }

  double recordDump({
    required double dischargedVolume,
    required double dischargeWorldX,
    required double bucketVolumeBeforeDump,
  }) {
    final prevState = _mission.progress.state;
    final creditedDisposed = _mission.recordDump(
      dischargedVolume: dischargedVolume,
      dischargeWorldX: dischargeWorldX,
      bucketVolumeBeforeDump: bucketVolumeBeforeDump,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (_mission.isDirty) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return creditedDisposed;
  }

  bool recordPickup({
    required String objectId,
    required String objectType,
    required double worldX,
    double amount = 1.0,
    String? targetObjectiveId,
  }) {
    final prevState = _mission.progress.state;
    final mutated = _mission.recordPickup(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      amount: amount,
      targetObjectiveId: targetObjectiveId,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (mutated) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return mutated;
  }

  bool recordDelivery({
    required String objectId,
    required String objectType,
    required double worldX,
    double amount = 1.0,
    String? targetObjectiveId,
  }) {
    final prevState = _mission.progress.state;
    final mutated = _mission.recordDelivery(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      amount: amount,
      targetObjectiveId: targetObjectiveId,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (mutated) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return mutated;
  }

  bool recordDebrisClear({
    required String objectId,
    required String objectType,
    required double worldX,
    String? targetObjectiveId,
  }) {
    final prevState = _mission.progress.state;
    final mutated = _mission.recordDebrisClear(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      targetObjectiveId: targetObjectiveId,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (mutated) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return mutated;
  }

  bool recordRoadbedPrep({
    required double effortAmount,
    required double worldX,
    String? targetObjectiveId,
  }) {
    final prevState = _mission.progress.state;
    final mutated = _mission.recordRoadbedPrep(
      effortAmount: effortAmount,
      worldX: worldX,
      targetObjectiveId: targetObjectiveId,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (mutated) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return mutated;
  }

  bool recordPrecisionPlace({
    required String objectId,
    required String objectType,
    required double worldX,
    String? targetObjectiveId,
  }) {
    final prevState = _mission.progress.state;
    final mutated = _mission.recordPrecisionPlace(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      targetObjectiveId: targetObjectiveId,
    );
    _handleCompletionTransitionIfNeeded(prevState);
    if (mutated) {
      _campaignDelegate?.onActiveProgressUpdated();
      _publishUi();
    }
    return mutated;
  }

  bool queueCheckpoint({bool force = false}) {
    final shouldSave = force || _mission.isDirty;
    if (!shouldSave) return false;
    final savedMission = _archiveBackend.queueSave(_mission.toSnapshot());
    final savedCampaign =
        _campaignDelegate?.queueCampaignCheckpoint(force: true) ?? true;
    if (savedMission && savedCampaign) {
      _mission.clearDirtyFlag();
    }
    return savedMission && savedCampaign;
  }

  Future<void> flushPending() => _archiveBackend.flushPending();

  /// Resets live mission counters, completion, reward state, and reopens briefing cleanly.
  void resetForWorldReset(
    int nextGeneration, {
    MissionConfig? initialConfig,
  }) {
    if (initialConfig != null &&
        initialConfig.missionId != _mission.config.missionId) {
      _mission = ExcavationMission(
        config: initialConfig,
        worldGeneration: nextGeneration,
      );
    }
    _mission.resetForGeneration(nextGeneration);
    _isBriefingVisible = true;
    _isCompletionModalDismissed = false;
    _lastCompletionCoinsGranted = 0;
    _unlockedNextMissionTitle = null;
    _publishUi(force: true);
  }

  void dispose() {
    uiNotifier.dispose();
  }
}
