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

  static List<MissionConfig> eightLevelCampaignMissions() => [
        MissionConfig.mission01Foundation(),            // Level 1: Excavator Foundation
        MissionConfig.mission02RoadsideTrench(),          // Level 2: Excavator Roadside Trench
        MissionConfig.mission03ConstructionClearance(),  // Level 3: Excavator Site Clearance
        MissionConfig.mission04DumpTruckSite(),          // Level 4: DUMP TRUCK (Dedicated Level 4)
        MissionConfig.mission05TelehandlerSite(),        // Level 5: TELEHANDLER (Dedicated Level 5)
        MissionConfig.mission06UtilityExcavationSite(),  // Level 6: EXCAVATOR Utility Trench (Reassigned)
        MissionConfig.mission07HeavyHaulLowboySite(),    // Level 7: HEAVY HAUL TRUCK + LOWBOY TRAILER
        MissionConfig.mission08MobileCraneSite(),        // Level 8: MOBILE CRANE (Dedicated Level 8)
      ];

  static List<MissionConfig> thirtyLevelCampaignMissions() => [
        ...eightLevelCampaignMissions(),
        ...MissionConfig.extendedCampaignMissions(),
      ];

  static List<MissionConfig> multiObjectiveCampaignMissions() => [
        ...thirtyLevelCampaignMissions(),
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

  /// All campaign levels are immediately accessible without sequential gating.
  String unlockRequirementLabel(String missionId) => 'Available';
}
