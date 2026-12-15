import 'dart:math' as math;

import '../world/terrain/terrain_component.dart';
import 'mission_archive.dart';
import 'mission_config.dart';
import 'mission_progress.dart';
import 'mission_state.dart';
import 'objectives/construction_objective_event.dart';
import 'objectives/construction_objective_tracker.dart';

/// Domain controller for a construction mission supporting both legacy excavation
/// and the Stage 16.2 multi-objective framework.
class ExcavationMission {
  ExcavationMission({
    MissionConfig? config,
    int worldGeneration = 1,
  })  : config = config ?? MissionConfig.mission01Foundation(),
        _progress = MissionProgress.initial(
          missionId: (config ?? MissionConfig.mission01Foundation()).missionId,
          worldGeneration: worldGeneration,
        ),
        _objectiveTracker = ConstructionObjectiveTracker(
          definitions: (config ?? MissionConfig.mission01Foundation()).objectives,
        );

  final MissionConfig config;
  MissionProgress _progress;
  final ConstructionObjectiveTracker _objectiveTracker;
  bool _dirty = false;

  MissionProgress get progress => _progress;
  ConstructionObjectiveTracker get objectiveTracker => _objectiveTracker;
  bool get isDirty => _dirty;

  void clearDirtyFlag() {
    _dirty = false;
  }

  /// Starts the mission from the briefing state so actions begin counting.
  bool startMission() {
    if (_progress.state != MissionState.briefing) {
      return false;
    }
    _progress = _progress.copyWith(
      state: MissionState.active,
      missionStarted: true,
    );
    _dirty = true;
    return true;
  }

  /// Updates live HUD telemetry observations without mutating persisted objectives.
  void updateLiveObservations({
    required double bucketSoilVolume,
    required double? bucketTipWorldX,
    required double? terrainDepthAtTipPx,
  }) {
    final safeBucket = bucketSoilVolume.isFinite
        ? math.max(0.0, bucketSoilVolume)
        : _progress.bucketSoilVolume;
    final inZoneDepth = (bucketTipWorldX != null &&
            terrainDepthAtTipPx != null &&
            config.excavationZone.containsX(bucketTipWorldX))
        ? math.max(0.0, terrainDepthAtTipPx)
        : 0.0;
    final clampedCredited =
        math.min(_progress.creditedBucketSoilVolume, safeBucket);

    _progress = _progress.copyWith(
      bucketSoilVolume: safeBucket,
      creditedBucketSoilVolume: clampedCredited,
      currentDepthPx: inZoneDepth,
    );
  }

  /// Records a genuine terrain deformation step.
  double recordDig(
    TerrainDigResult digResult, {
    double? collectedVolume,
    double? bucketCurrentVolumeAfterCollect,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) {
      return 0.0;
    }
    if (!digResult.validDig || digResult.removedVolume <= 0.0) {
      return 0.0;
    }

    final ratioCollected = collectedVolume != null && digResult.removedVolume > 0.0
        ? (collectedVolume / digResult.removedVolume).clamp(0.0, 1.0)
        : 1.0;

    final zone = config.excavationZone;
    final inZoneRemoved =
        digResult.removedVolumeInRange(zone.minX, zone.maxX) * ratioCollected;
    final inZoneMaxDepth = digResult.maxDepthInRange(zone.minX, zone.maxX);

    final nextBucketVol = bucketCurrentVolumeAfterCollect ?? _progress.bucketSoilVolume;
    final nextExcavated = _progress.excavatedVolume + inZoneRemoved;
    final nextMaxDepth = math.max(_progress.maxDepthAchievedPx, inZoneMaxDepth);
    final rawCredited = _progress.creditedBucketSoilVolume + inZoneRemoved;
    final nextCredited = bucketCurrentVolumeAfterCollect != null
        ? math.min(rawCredited, math.max(0.0, bucketCurrentVolumeAfterCollect))
        : rawCredited;

    final meaningfulChange = inZoneRemoved > 1e-6 ||
        nextMaxDepth > _progress.maxDepthAchievedPx + 1e-6;

    _progress = _progress.copyWith(
      excavatedVolume: nextExcavated,
      maxDepthAchievedPx: nextMaxDepth,
      currentDepthPx: inZoneMaxDepth > 0.0 ? inZoneMaxDepth : _progress.currentDepthPx,
      bucketSoilVolume: math.max(0.0, nextBucketVol),
      creditedBucketSoilVolume: math.max(0.0, nextCredited),
    );

    _objectiveTracker.processEvent(ExcavationDigEvent(
      removedVolume: inZoneRemoved,
      maxDepthPx: inZoneMaxDepth,
      worldX: (zone.minX + zone.maxX) * 0.5,
    ));

    if (meaningfulChange) {
      _dirty = true;
      _evaluateCompletion();
    }
    return inZoneRemoved;
  }

  /// Records an actual soil discharge into disposal zone.
  double recordDump({
    required double dischargedVolume,
    required double dischargeWorldX,
    required double bucketVolumeBeforeDump,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) {
      return 0.0;
    }
    if (!dischargedVolume.isFinite ||
        dischargedVolume <= 0.0 ||
        !bucketVolumeBeforeDump.isFinite ||
        bucketVolumeBeforeDump <= 0.0) {
      return 0.0;
    }

    final share =
        (_progress.creditedBucketSoilVolume / bucketVolumeBeforeDump).clamp(0.0, 1.0);
    final drainedMissionSoil = math.min(
      _progress.creditedBucketSoilVolume,
      dischargedVolume * share,
    );
    final remainingBucket = math.max(0.0, bucketVolumeBeforeDump - dischargedVolume);
    final nextCredited = remainingBucket <= 1e-6
        ? 0.0
        : math.max(0.0, _progress.creditedBucketSoilVolume - drainedMissionSoil);

    final inDisposalZone = config.disposalZone.containsX(dischargeWorldX);
    final creditedDisposed = inDisposalZone ? drainedMissionSoil : 0.0;

    _progress = _progress.copyWith(
      bucketSoilVolume: remainingBucket,
      creditedBucketSoilVolume: math.min(nextCredited, remainingBucket),
      disposedVolume: _progress.disposedVolume + creditedDisposed,
    );

    _objectiveTracker.processEvent(ExcavationDumpEvent(
      dischargedVolume: creditedDisposed,
      worldX: dischargeWorldX,
    ));

    _dirty = true;
    _evaluateCompletion();
    return creditedDisposed;
  }

  /// Records material pickup event.
  bool recordPickup({
    required String objectId,
    required String objectType,
    required double worldX,
    double amount = 1.0,
    String? targetObjectiveId,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) return false;
    final mutated = _objectiveTracker.processEvent(MaterialPickupEvent(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      amount: amount,
      targetObjectiveId: targetObjectiveId,
    ));
    if (mutated) {
      _dirty = true;
      _evaluateCompletion();
    }
    return mutated;
  }

  /// Records material delivery event.
  bool recordDelivery({
    required String objectId,
    required String objectType,
    required double worldX,
    double amount = 1.0,
    String? targetObjectiveId,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) return false;
    final mutated = _objectiveTracker.processEvent(MaterialDeliveryEvent(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      amount: amount,
      targetObjectiveId: targetObjectiveId,
    ));
    if (mutated) {
      _dirty = true;
      _evaluateCompletion();
    }
    return mutated;
  }

  /// Records obstacle clearing event.
  bool recordDebrisClear({
    required String objectId,
    required String objectType,
    required double worldX,
    String? targetObjectiveId,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) return false;
    final mutated = _objectiveTracker.processEvent(DebrisClearEvent(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      targetObjectiveId: targetObjectiveId,
    ));
    if (mutated) {
      _dirty = true;
      _evaluateCompletion();
    }
    return mutated;
  }

  /// Records roadbed preparation event.
  bool recordRoadbedPrep({
    required double effortAmount,
    required double worldX,
    String? targetObjectiveId,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) return false;
    final mutated = _objectiveTracker.processEvent(RoadbedPrepEvent(
      effortAmount: effortAmount,
      worldX: worldX,
      targetObjectiveId: targetObjectiveId,
    ));
    if (mutated) {
      _dirty = true;
      _evaluateCompletion();
    }
    return mutated;
  }

  /// Records precision placement event.
  bool recordPrecisionPlace({
    required String objectId,
    required String objectType,
    required double worldX,
    String? targetObjectiveId,
  }) {
    if (_progress.state != MissionState.active || !_progress.missionStarted) return false;
    final mutated = _objectiveTracker.processEvent(PrecisionPlaceEvent(
      objectId: objectId,
      objectType: objectType,
      worldX: worldX,
      targetObjectiveId: targetObjectiveId,
    ));
    if (mutated) {
      _dirty = true;
      _evaluateCompletion();
    }
    return mutated;
  }

  /// Transitions to [MissionState.completed] and awards coins once when all mandatory objectives pass.
  bool _evaluateCompletion() {
    if (_progress.state != MissionState.active || !_progress.missionStarted) {
      return false;
    }
    final hasCustomObjectives =
        config.customObjectives != null && config.customObjectives!.isNotEmpty;
    final excavationMet =
        hasCustomObjectives ? true : _progress.allObjectivesMet(config);
    final trackerMet = _objectiveTracker.allMandatoryCompleted;

    if (!excavationMet || !trackerMet) {
      return false;
    }

    final alreadyClaimed = _progress.rewardClaimed;
    _progress = _progress.copyWith(
      state: MissionState.completed,
      rewardClaimed: true,
      coinsAwarded:
          alreadyClaimed ? _progress.coinsAwarded : config.rewardCoins,
    );
    _dirty = true;
    return true;
  }

  /// Creates an atomic persistence snapshot for the current mission progress.
  MissionSnapshot toSnapshot() => MissionSnapshot(
        worldGeneration: _progress.worldGeneration,
        missionId: _progress.missionId,
        state: _progress.state,
        missionStarted: _progress.missionStarted,
        excavatedVolume: _progress.excavatedVolume,
        maxDepthAchievedPx: _progress.maxDepthAchievedPx,
        creditedBucketSoilVolume: _progress.creditedBucketSoilVolume,
        disposedVolume: _progress.disposedVolume,
        rewardClaimed: _progress.rewardClaimed,
        coinsAwarded: _progress.coinsAwarded,
        objectiveStates: _objectiveTracker.exportStates(),
      );

  /// Restores persisted state strictly for matching [activeGeneration] and [config.missionId].
  bool restoreFromSnapshot(
    MissionSnapshot? snapshot, {
    required int activeGeneration,
    double currentBucketSoilVolume = 0.0,
  }) {
    if (snapshot == null ||
        snapshot.worldGeneration != activeGeneration ||
        snapshot.missionId != config.missionId) {
      resetForGeneration(activeGeneration, bucketSoilVolume: currentBucketSoilVolume);
      return false;
    }

    final clampedCredited = math.min(
      math.max(0.0, snapshot.creditedBucketSoilVolume),
      math.max(0.0, currentBucketSoilVolume),
    );
    final resolvedState = snapshot.state;
    final rewardClaimed = snapshot.rewardClaimed || resolvedState == MissionState.completed;
    final coins = rewardClaimed
        ? (snapshot.coinsAwarded > 0 ? snapshot.coinsAwarded : config.rewardCoins)
        : 0;

    _progress = MissionProgress(
      missionId: snapshot.missionId,
      worldGeneration: activeGeneration,
      state: resolvedState,
      missionStarted: snapshot.missionStarted ||
          resolvedState != MissionState.briefing,
      excavatedVolume: snapshot.excavatedVolume,
      currentDepthPx: 0.0,
      maxDepthAchievedPx: snapshot.maxDepthAchievedPx,
      bucketSoilVolume: math.max(0.0, currentBucketSoilVolume),
      creditedBucketSoilVolume: clampedCredited,
      disposedVolume: snapshot.disposedVolume,
      rewardClaimed: rewardClaimed,
      coinsAwarded: coins,
    );

    _objectiveTracker.restoreStates(snapshot.objectiveStates);
    _dirty = false;
    return true;
  }

  /// Resets all mission objectives, reward flags, and counters for [nextGeneration].
  void resetForGeneration(
    int nextGeneration, {
    double bucketSoilVolume = 0.0,
  }) {
    _progress = MissionProgress.initial(
      missionId: config.missionId,
      worldGeneration: nextGeneration,
    ).copyWith(bucketSoilVolume: math.max(0.0, bucketSoilVolume));
    _objectiveTracker.resetAll();
    _dirty = false;
  }
}
