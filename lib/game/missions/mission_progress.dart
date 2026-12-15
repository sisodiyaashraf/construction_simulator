import 'dart:math' as math;

import 'mission_config.dart';
import 'mission_state.dart';

/// Immutable progress metrics tracked against a [MissionConfig].
class MissionProgress {
  const MissionProgress({
    required this.missionId,
    required this.worldGeneration,
    required this.state,
    required this.missionStarted,
    required this.excavatedVolume,
    required this.currentDepthPx,
    required this.maxDepthAchievedPx,
    required this.bucketSoilVolume,
    required this.creditedBucketSoilVolume,
    required this.disposedVolume,
    required this.rewardClaimed,
    required this.coinsAwarded,
  });

  factory MissionProgress.initial({
    required String missionId,
    int worldGeneration = 1,
  }) =>
      MissionProgress(
        missionId: missionId,
        worldGeneration: worldGeneration,
        state: MissionState.briefing,
        missionStarted: false,
        excavatedVolume: 0.0,
        currentDepthPx: 0.0,
        maxDepthAchievedPx: 0.0,
        bucketSoilVolume: 0.0,
        creditedBucketSoilVolume: 0.0,
        disposedVolume: 0.0,
        rewardClaimed: false,
        coinsAwarded: 0,
      );

  final String missionId;
  final int worldGeneration;
  final MissionState state;
  final bool missionStarted;
  final double excavatedVolume;
  final double currentDepthPx;
  final double maxDepthAchievedPx;
  final double bucketSoilVolume;
  final double creditedBucketSoilVolume;
  final double disposedVolume;
  final bool rewardClaimed;
  final int coinsAwarded;

  MissionCompletionStatus get completionStatus {
    if (state == MissionState.completed) {
      return MissionCompletionStatus.completed;
    }
    if (state == MissionState.active && missionStarted) {
      return MissionCompletionStatus.inProgress;
    }
    return MissionCompletionStatus.incomplete;
  }

  bool isDepthMet(MissionConfig config) =>
      maxDepthAchievedPx >= config.requiredDepthPx - 1e-3;

  bool isExcavationVolumeMet(MissionConfig config) =>
      excavatedVolume >= config.requiredVolume - 1e-3;

  bool isDisposalVolumeMet(MissionConfig config) =>
      disposedVolume >= config.requiredVolume - 1e-3;

  bool allObjectivesMet(MissionConfig config) {
    if (config.customObjectives != null && config.customObjectives!.isNotEmpty) {
      return state == MissionState.completed;
    }
    return isDepthMet(config) &&
        isExcavationVolumeMet(config) &&
        isDisposalVolumeMet(config);
  }

  double depthRatio(MissionConfig config) =>
      (maxDepthAchievedPx / config.requiredDepthPx).clamp(0.0, 1.0);

  double excavationRatio(MissionConfig config) =>
      (excavatedVolume / config.requiredVolume).clamp(0.0, 1.0);

  double disposalRatio(MissionConfig config) =>
      (disposedVolume / config.requiredVolume).clamp(0.0, 1.0);

  double overallProgress(
    MissionConfig config, {
    double? customObjectiveRatio,
  }) {
    if (state == MissionState.completed) return 1.0;
    if (config.customObjectives != null &&
        config.customObjectives!.isNotEmpty &&
        customObjectiveRatio != null) {
      if (customObjectiveRatio >= 1.0 - 1e-4 && missionStarted) {
        return 1.0;
      }
      return math.min(0.99, customObjectiveRatio.clamp(0.0, 0.99));
    }
    final raw = (depthRatio(config) +
            excavationRatio(config) +
            disposalRatio(config)) /
        3.0;
    if (allObjectivesMet(config) && missionStarted) {
      return 1.0;
    }
    return math.min(0.99, raw.clamp(0.0, 0.99));
  }

  int overallProgressPercent(
    MissionConfig config, {
    double? customObjectiveRatio,
  }) =>
      (overallProgress(config, customObjectiveRatio: customObjectiveRatio) *
              100.0)
          .round()
          .clamp(0, 100);

  MissionProgress copyWith({
    String? missionId,
    int? worldGeneration,
    MissionState? state,
    bool? missionStarted,
    double? excavatedVolume,
    double? currentDepthPx,
    double? maxDepthAchievedPx,
    double? bucketSoilVolume,
    double? creditedBucketSoilVolume,
    double? disposedVolume,
    bool? rewardClaimed,
    int? coinsAwarded,
  }) {
    return MissionProgress(
      missionId: missionId ?? this.missionId,
      worldGeneration: worldGeneration ?? this.worldGeneration,
      state: state ?? this.state,
      missionStarted: missionStarted ?? this.missionStarted,
      excavatedVolume: excavatedVolume ?? this.excavatedVolume,
      currentDepthPx: currentDepthPx ?? this.currentDepthPx,
      maxDepthAchievedPx: maxDepthAchievedPx ?? this.maxDepthAchievedPx,
      bucketSoilVolume: bucketSoilVolume ?? this.bucketSoilVolume,
      creditedBucketSoilVolume:
          creditedBucketSoilVolume ?? this.creditedBucketSoilVolume,
      disposedVolume: disposedVolume ?? this.disposedVolume,
      rewardClaimed: rewardClaimed ?? this.rewardClaimed,
      coinsAwarded: coinsAwarded ?? this.coinsAwarded,
    );
  }
}
