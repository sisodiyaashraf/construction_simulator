import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_config.dart';
import 'package:construction_simulator/game/missions/campaign_state.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/overlays/mission_card_widget.dart';
import 'package:construction_simulator/game/overlays/mission_selection_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.1.2 — Production 30-Level Campaign & Level 6 Reassignment', () {
    test('Production CampaignConfig.thirtyLevels() defines 30 unique active-fleet missions', () {
      final campaign = CampaignConfig.thirtyLevels();
      expect(campaign.totalMissions, 30);

      final ids = <String>{};
      for (int i = 0; i < campaign.missions.length; i++) {
        final m = campaign.missions[i];
        expect(m.missionNumber, i + 1);
        expect(ids.add(m.missionId), isTrue, reason: 'Duplicate ID at level ${i + 1}');
        expect(m.assignedVehicle, isNotNull);
        expect(m.assignedVehicle, isNot(VehicleType.backhoeLoader));
        expect(m.assignedVehicle, isNot(VehicleType.cementMixer));
        expect(VehicleRegistry.definitionForType(m.assignedVehicle!).isCampaignEnabled, isTrue);
        expect(m.objectives, isNotEmpty);
      }

      // Level 6 reassigned from Backhoe Loader to Excavator
      final l6 = campaign.missions[5];
      expect(l6.missionId, 'utility_trench_site_06');
      expect(l6.assignedVehicle, VehicleType.excavator);
      expect(l6.rewardCoins, 3000);
      expect(l6.objectives.length, 3);

      // Levels 1-5 and 7-8 preserved
      expect(campaign.missions[0].missionId, 'foundation_excavation_01');
      expect(campaign.missions[1].missionId, 'roadside_trench_02');
      expect(campaign.missions[2].missionId, 'construction_clearance_03');
      expect(campaign.missions[3].missionId, 'dump_truck_site_04');
      expect(campaign.missions[4].missionId, 'telehandler_site_05');
      expect(campaign.missions[6].missionId, 'heavy_haul_site_07');
      expect(campaign.missions[7].missionId, 'mobile_crane_site_08');
    });

    test('Production MissionRegistry.multiObjectiveCampaignMissions() returns 30 missions', () {
      final list = MissionRegistry.multiObjectiveCampaignMissions();
      expect(list.length, 30);
    });

    testWidgets('All 30 production levels are immediately unlocked, selectable, and render cleanly', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final missions = game.campaignManager.config.missions;
      expect(missions.length, 30);

      for (final m in missions) {
        expect(game.campaignManager.isMissionUnlocked(m.missionId), isTrue);
        expect(
          game.campaignUiNotifier.value.progress.cardStatusFor(m.missionId),
          isNot(MissionCardStatus.locked),
        );
      }

      // Sample selection across reassigned & extended levels in any order
      for (final id in const [
        'mega_tower_finale_30',
        'utility_trench_site_06',
        'quarry_haul_site_09',
        'viaduct_girder_haul_13',
        'pier_cap_rigging_19',
        'pipeline_corridor_25',
      ]) {
        expect(game.campaignManager.selectMission(id), isTrue);
        final expected = missions.firstWhere((m) => m.missionId == id).assignedVehicle;
        expect(game.world.vehicleManager.activeVehicleType, expected);
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MissionSelectionOverlayWidget(game: game),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(MissionCardWidget), findsNWidgets(30));
      expect(tester.takeException(), isNull);
    });
  });
}
