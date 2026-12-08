import 'dart:math' as math;

/// Visual & progression states displayed on Mission Selection cards.
enum MissionCardStatus {
  locked,
  unlocked,
  inProgress,
  completed,
}

extension MissionCardStatusLabels on MissionCardStatus {
  String get displayLabel {
    switch (this) {
      case MissionCardStatus.locked:
        return 'LOCKED';
      case MissionCardStatus.unlocked:
        return 'UNLOCKED';
      case MissionCardStatus.inProgress:
        return 'IN PROGRESS';
      case MissionCardStatus.completed:
        return 'COMPLETED';
    }
  }
}

/// Historical best metrics achieved for one mission across attempts & replays.
class MissionBestResult {
  const MissionBestResult({
    this.maxDepthPx = 0.0,
    this.excavatedVolume = 0.0,
    this.disposedVolume = 0.0,
    this.completed = false,
  });

  final double maxDepthPx;
  final double excavatedVolume;
  final double disposedVolume;
  final bool completed;

  bool get hasAttemptData =>
      completed || maxDepthPx > 0.0 || excavatedVolume > 0.0 || disposedVolume > 0.0;

  MissionBestResult mergeAttempt({
    required double attemptMaxDepthPx,
    required double attemptExcavatedVolume,
    required double attemptDisposedVolume,
    required bool attemptCompleted,
  }) {
    return MissionBestResult(
      maxDepthPx: math.max(maxDepthPx, math.max(0.0, attemptMaxDepthPx)),
      excavatedVolume: math.max(
        excavatedVolume,
        math.max(0.0, attemptExcavatedVolume),
      ),
      disposedVolume: math.max(
        disposedVolume,
        math.max(0.0, attemptDisposedVolume),
      ),
      completed: completed || attemptCompleted,
    );
  }

  Map<String, dynamic> toJsonMap() => {
        'max_depth_px': maxDepthPx,
        'excavated_volume': excavatedVolume,
        'disposed_volume': disposedVolume,
        'completed': completed,
      };

  static MissionBestResult fromJsonMap(Map<String, dynamic> map) {
    double parseNonNeg(String key) {
      final raw = map[key];
      if (raw is! num) {
        throw FormatException('Missing numeric best_result.$key');
      }
      final val = raw.toDouble();
      if (!val.isFinite || val < 0.0) {
        throw FormatException('Invalid best_result.$key: $val');
      }
      return val;
    }

    final completed = map['completed'];
    if (completed is! bool) {
      throw const FormatException('Missing bool best_result.completed');
    }

    return MissionBestResult(
      maxDepthPx: parseNonNeg('max_depth_px'),
      excavatedVolume: parseNonNeg('excavated_volume'),
      disposedVolume: parseNonNeg('disposed_volume'),
      completed: completed,
    );
  }
}

/// Persistent per-mission campaign progression record independent of the active attempt.
class MissionCampaignEntry {
  const MissionCampaignEntry({
    required this.missionId,
    required this.unlocked,
    required this.completed,
    required this.rewardClaimed,
    required this.attemptCount,
    required this.replayCount,
    this.bestResult = const MissionBestResult(),
  });

  factory MissionCampaignEntry.initial({
    required String missionId,
    required bool unlocked,
  }) =>
      MissionCampaignEntry(
        missionId: missionId,
        unlocked: unlocked,
        completed: false,
        rewardClaimed: false,
        attemptCount: 0,
        replayCount: 0,
        bestResult: const MissionBestResult(),
      );

  final String missionId;
  final bool unlocked;
  final bool completed;
  final bool rewardClaimed;
  final int attemptCount;
  final int replayCount;
  final MissionBestResult bestResult;

  MissionCampaignEntry copyWith({
    bool? unlocked,
    bool? completed,
    bool? rewardClaimed,
    int? attemptCount,
    int? replayCount,
    MissionBestResult? bestResult,
  }) {
    return MissionCampaignEntry(
      missionId: missionId,
      unlocked: unlocked ?? this.unlocked,
      completed: completed ?? this.completed,
      rewardClaimed: rewardClaimed ?? this.rewardClaimed,
      attemptCount: attemptCount ?? this.attemptCount,
      replayCount: replayCount ?? this.replayCount,
      bestResult: bestResult ?? this.bestResult,
    );
  }

  Map<String, dynamic> toJsonMap() => {
        'mission_id': missionId,
        'unlocked': unlocked,
        'completed': completed,
        'reward_claimed': rewardClaimed,
        'attempt_count': attemptCount,
        'replay_count': replayCount,
        'best_result': bestResult.toJsonMap(),
      };

  static MissionCampaignEntry fromJsonMap(Map<String, dynamic> map) {
    final missionId = map['mission_id'];
    final unlocked = map['unlocked'];
    final completed = map['completed'];
    final rewardClaimed = map['reward_claimed'];
    final attemptCount = map['attempt_count'];
    final replayCount = map['replay_count'];
    final rawBest = map['best_result'];

    if (missionId is! String || missionId.trim().isEmpty) {
      throw const FormatException('Missing campaign entry mission_id.');
    }
    if (unlocked is! bool || completed is! bool || rewardClaimed is! bool) {
      throw const FormatException('Missing campaign entry boolean flags.');
    }
    if (attemptCount is! int || attemptCount < 0) {
      throw FormatException('Invalid attempt_count: $attemptCount');
    }
    if (replayCount is! int || replayCount < 0) {
      throw FormatException('Invalid replay_count: $replayCount');
    }
    if (rawBest is! Map<String, dynamic>) {
      throw const FormatException('Missing best_result map.');
    }

    return MissionCampaignEntry(
      missionId: missionId.trim(),
      unlocked: unlocked,
      completed: completed,
      rewardClaimed: rewardClaimed,
      attemptCount: attemptCount,
      replayCount: replayCount,
      bestResult: MissionBestResult.fromJsonMap(rawBest),
    );
  }
}
