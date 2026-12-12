import 'mission_config.dart';

/// Data-driven ordered catalog of playable construction missions.
class MissionRegistry {
  MissionRegistry({
    List<MissionConfig>? missions,
  }) : _missions = List<MissionConfig>.unmodifiable(
          missions ?? defaultCampaignMissions(),
        ) {
    assert(_missions.isNotEmpty);
    final ids = <String>{};
    for (final m in _missions) {
      assert(ids.add(m.missionId), 'Duplicate missionId: ${m.missionId}');
    }
  }

  static List<MissionConfig> defaultCampaignMissions() => [
        MissionConfig.mission01Foundation(),
        MissionConfig.mission02RoadsideTrench(),
        MissionConfig.mission03ConstructionClearance(),
      ];

  static List<MissionConfig> multiObjectiveCampaignMissions() => [
        MissionConfig.mission01Foundation(),
        MissionConfig.mission02RoadsideTrench(),
        MissionConfig.mission03ConstructionClearance(),
        MissionConfig.mission04MultiObjectiveSite(),
        MissionConfig.mission05MultiStepSite(),
        MissionConfig.mission06TelehandlerSite(),
      ];

  final List<MissionConfig> _missions;

  List<MissionConfig> get missions => _missions;
  int get count => _missions.length;
  MissionConfig get firstMission => _missions.first;

  bool containsId(String missionId) =>
      _missions.any((m) => m.missionId == missionId);

  MissionConfig? findById(String missionId) {
    for (final m in _missions) {
      if (m.missionId == missionId) return m;
    }
    return null;
  }

  MissionConfig getByIdOrFirst(String missionId) =>
      findById(missionId) ?? firstMission;

  int indexOf(String missionId) {
    for (int i = 0; i < _missions.length; i++) {
      if (_missions[i].missionId == missionId) return i;
    }
    return -1;
  }

  /// Returns the mission immediately preceding [missionId] in sequential unlock order.
  MissionConfig? prerequisiteFor(String missionId) {
    final idx = indexOf(missionId);
    if (idx <= 0) return null;
    return _missions[idx - 1];
  }

  /// Returns the mission unlocked right after completing [missionId].
  MissionConfig? nextAfter(String missionId) {
    final idx = indexOf(missionId);
    if (idx < 0 || idx + 1 >= _missions.length) return null;
    return _missions[idx + 1];
  }

  String unlockRequirementLabel(String missionId) {
    final prereq = prerequisiteFor(missionId);
    if (prereq == null) return 'Available';
    final numLabel = prereq.missionNumber.toString().padLeft(2, '0');
    return 'Complete Mission $numLabel to unlock.';
  }
}
