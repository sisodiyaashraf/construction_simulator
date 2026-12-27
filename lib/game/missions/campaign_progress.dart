import 'campaign_config.dart';
import 'campaign_state.dart';
import 'mission_progress.dart';
import 'mission_state.dart';
import 'player_wallet.dart';

/// Immutable snapshot of full campaign state used for queries and UI projection.
class CampaignProgressSnapshot {
  const CampaignProgressSnapshot({
    required this.worldGeneration,
    required this.selectedMissionId,
    required this.entries,
    required this.walletBalance,
    required this.transactions,
    required this.activeAttemptProgress,
  });

  final int worldGeneration;
  final String selectedMissionId;
  final Map<String, MissionCampaignEntry> entries;
  final int walletBalance;
  final List<RewardTransaction> transactions;
  final MissionProgress activeAttemptProgress;

  int get completedCount {
    int count = 0;
    for (final entry in entries.values) {
      if (entry.completed) count++;
    }
    return count;
  }

  MissionCampaignEntry? entryFor(String missionId) => entries[missionId];

  bool isUnlocked(String missionId) => entries.containsKey(missionId);
  bool isCompleted(String missionId) => entries[missionId]?.completed ?? false;

  /// Resolves the UI card status for [missionId] given the live attempt.
  /// All registered campaign levels remain unlocked and playable immediately.
  MissionCardStatus cardStatusFor(String missionId) {
    final entry = entries[missionId];
    if (entry == null) {
      return MissionCardStatus.locked;
    }
    if (missionId == selectedMissionId &&
        activeAttemptProgress.state == MissionState.active &&
        activeAttemptProgress.missionStarted) {
      return MissionCardStatus.inProgress;
    }
    if (entry.completed) {
      return MissionCardStatus.completed;
    }
    return MissionCardStatus.unlocked;
  }

  bool allMissionsCompleted(CampaignConfig config) =>
      completedCount >= config.totalMissions;
}
