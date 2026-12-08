import 'package:flutter/foundation.dart';

import '../world/terrain/terrain_component.dart';
import 'excavation_mission.dart';
import 'mission_archive.dart';
import 'mission_config.dart';
import 'mission_progress.dart';
import 'mission_state.dart';

/// Immutable UI presentation state published to mission HUD, briefing, and completion overlays.
class MissionUiState {
  const MissionUiState({
    required this.config,
    required this.progress,
    required this.isBriefingVisible,
    required this.isCompletionModalVisible,
    required this.isHudCollapsed,
  });

  final MissionConfig config;
  final MissionProgress progress;
  final bool isBriefingVisible;
  final bool isCompletionModalVisible;
  final bool isHudCollapsed;

  MissionState get state => progress.state;
  MissionCompletionStatus get completionStatus => progress.completionStatus;
  int get totalCoins => progress.coinsAwarded;
  int get overallPercent => progress.overallProgressPercent(config);
  double get overallProgress => progress.overallProgress(config);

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
        other.isHudCollapsed == isHudCollapsed;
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
      );
}

/// Coordinates active [ExcavationMission], atomic [MissionArchiveBackend],
/// UI panel visibility, and reactive [uiNotifier] updates for Flame overlays.
class MissionManager {
  MissionManager({
    MissionConfig? config,
    MissionArchiveBackend? archiveBackend,
  })  : config = config ?? MissionConfig.mission01Foundation(),
        _archiveBackend = archiveBackend ?? MemoryMissionArchive(),
        _mission = ExcavationMission(
          config: config ?? MissionConfig.mission01Foundation(),
        ) {
    uiNotifier = ValueNotifier<MissionUiState>(_buildUiState());
  }

  final MissionConfig config;
  MissionArchiveBackend _archiveBackend;
  final ExcavationMission _mission;

  late final ValueNotifier<MissionUiState> uiNotifier;
  bool _isBriefingVisible = true;
  bool _isCompletionModalDismissed = false;
  bool _isHudCollapsed = false;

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

  MissionUiState _buildUiState() => MissionUiState(
        config: config,
        progress: _mission.progress,
        isBriefingVisible: _isBriefingVisible,
        isCompletionModalVisible: isCompletionModalVisible,
        isHudCollapsed: _isHudCollapsed,
      );

  void _publishUi({bool force = false}) {
    final next = _buildUiState();
    if (force || uiNotifier.value != next) {
      uiNotifier.value = next;
    }
  }

  /// Hydrates mission progress from [archiveBackend] matching [activeGeneration].
  void restoreFromArchive({
    required int activeGeneration,
    double currentBucketSoilVolume = 0.0,
  }) {
    _archiveBackend.setAcceptedGeneration(activeGeneration);
    final restored = _mission.restoreFromSnapshot(
      _archiveBackend.loadedSnapshot,
      activeGeneration: activeGeneration,
      currentBucketSoilVolume: currentBucketSoilVolume,
    );
    if (restored) {
      _isBriefingVisible = _mission.progress.state == MissionState.briefing &&
          !_mission.progress.missionStarted;
      // Do not pop up an intrusive modal automatically on cold restart for an already-completed mission
      _isCompletionModalDismissed =
          _mission.progress.state == MissionState.completed;
    } else {
      _isBriefingVisible = true;
      _isCompletionModalDismissed = false;
    }
    _publishUi(force: true);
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

  /// Transitions Mission 01 from briefing to active, closes briefing, and checkpoints immediately.
  bool startMission() {
    final transitioned = _mission.startMission();
    _isBriefingVisible = false;
    if (transitioned) {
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
    if (_mission.progress.state == MissionState.completed &&
        prevState != MissionState.completed) {
      _isCompletionModalDismissed = false;
      queueCheckpoint(force: true);
    }
    if (credited > 0.0 || _mission.isDirty) {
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
    if (_mission.progress.state == MissionState.completed &&
        prevState != MissionState.completed) {
      _isCompletionModalDismissed = false;
      queueCheckpoint(force: true);
    }
    if (_mission.isDirty) {
      _publishUi();
    }
    return creditedDisposed;
  }

  bool queueCheckpoint({bool force = false}) {
    if (!force && !_mission.isDirty) return false;
    final saved = _archiveBackend.queueSave(_mission.toSnapshot());
    if (saved) {
      _mission.clearDirtyFlag();
    }
    return saved;
  }

  Future<void> flushPending() => _archiveBackend.flushPending();

  /// Resets live mission counters, completion, reward state, and reopens briefing cleanly.
  void resetForWorldReset(int nextGeneration) {
    _mission.resetForGeneration(nextGeneration);
    _isBriefingVisible = true;
    _isCompletionModalDismissed = false;
    _publishUi(force: true);
  }

  void dispose() {
    uiNotifier.dispose();
  }
}
