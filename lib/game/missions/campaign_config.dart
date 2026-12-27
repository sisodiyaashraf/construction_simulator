import 'mission_config.dart';
import 'mission_registry.dart';

/// Top-level immutable campaign definition uniting mission ordering and title.
class CampaignConfig {
  CampaignConfig({
    this.campaignId = 'main_campaign_01',
    this.title = 'SITE OPERATIONS CAMPAIGN',
    MissionRegistry? registry,
  }) : registry = registry ?? MissionRegistry();

  factory CampaignConfig.eightLevels() => CampaignConfig(
        registry: MissionRegistry(
          missions: MissionRegistry.eightLevelCampaignMissions(),
        ),
      );

  factory CampaignConfig.thirtyLevels() => CampaignConfig(
        registry: MissionRegistry(
          missions: MissionRegistry.thirtyLevelCampaignMissions(),
        ),
      );

  final String campaignId;
  final String title;
  final MissionRegistry registry;

  List<MissionConfig> get missions => registry.missions;
  int get totalMissions => registry.count;
}
