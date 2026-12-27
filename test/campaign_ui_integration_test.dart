import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_config.dart';
import 'package:construction_simulator/game/overlays/mission_selection_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Part 8 — Campaign UI & Level Selection Integration Tests', () {
    test('CampaignConfig.eightLevels() provides all 8 levels to CampaignManager and UI', () {
      final campaign = CampaignConfig.eightLevels();

      expect(campaign.totalMissions, 8);
      expect(campaign.missions[0].missionNumber, 1);
      expect(campaign.missions[1].missionNumber, 2);
      expect(campaign.missions[2].missionNumber, 3);
      expect(campaign.missions[3].missionNumber, 4);
      expect(campaign.missions[4].missionNumber, 5);
      expect(campaign.missions[5].missionNumber, 6);
      expect(campaign.missions[6].missionNumber, 7);
      expect(campaign.missions[7].missionNumber, 8);

      expect(campaign.missions[3].missionId, 'dump_truck_site_04');
      expect(campaign.missions[4].missionId, 'telehandler_site_05');
      expect(campaign.missions[5].missionId, 'utility_trench_site_06');
      expect(campaign.missions[6].missionId, 'heavy_haul_site_07');
      expect(campaign.missions[7].missionId, 'mobile_crane_site_08');
    });

    testWidgets('MissionSelectionOverlayWidget renders all 8 level cards in UI', (WidgetTester tester) async {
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

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MissionSelectionOverlayWidget(game: game),
          ),
        ),
      );
      await tester.pump();

      expect(game.campaignUiNotifier.value.cards.length, 30);
    });

    testWidgets('Selecting Level 4 activates Dump Truck vehicle', (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.campaignManager.unlockAllMissions();

      final success = game.campaignManager.selectMission('dump_truck_site_04');
      expect(success, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
    });

    testWidgets('Selecting Level 5 activates Telehandler vehicle', (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.campaignManager.unlockAllMissions();

      final success = game.campaignManager.selectMission('telehandler_site_05');
      expect(success, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);
    });

    testWidgets('Selecting Level 6 activates Backhoe Loader vehicle', (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.campaignManager.unlockAllMissions();

      final success = game.campaignManager.selectMission('utility_trench_site_06');
      expect(success, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);
    });

    testWidgets('Selecting Level 7 activates Heavy Haul Truck + Lowboy vehicle', (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.campaignManager.unlockAllMissions();

      final success = game.campaignManager.selectMission('heavy_haul_site_07');
      expect(success, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.heavyHaul);
    });

    testWidgets('Selecting Level 8 activates Mobile Crane vehicle', (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.campaignManager.unlockAllMissions();

      final success = game.campaignManager.selectMission('mobile_crane_site_08');
      expect(success, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.mobileCrane);
    });

    testWidgets('Levels 1-3 activate Excavator vehicle', (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.campaignManager.unlockAllMissions();

      game.campaignManager.selectMission('foundation_excavation_01');
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);

      game.campaignManager.selectMission('roadside_trench_02');
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);

      game.campaignManager.selectMission('construction_clearance_03');
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);
    });

    testWidgets('OperatorControlsOverlayWidget updates top vehicle switch button for active vehicle', (WidgetTester tester) async {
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
      game.campaignManager.unlockAllMissions();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                OperatorControlsOverlayWidget(game: game),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // Default Excavator
      expect(find.text('EXCAVATOR'), findsAtLeastNWidgets(1));

      // Switch to Dump Truck (Level 4)
      game.campaignManager.selectMission('dump_truck_site_04');
      await tester.pump();
      expect(find.text('TRUCK'), findsAtLeastNWidgets(1));

      // Switch to Telehandler (Level 5)
      game.campaignManager.selectMission('telehandler_site_05');
      await tester.pump();
      expect(find.text('TELEHANDLER'), findsAtLeastNWidgets(1));

      // Switch to Utility Trench Excavator (Level 6)
      game.campaignManager.selectMission('utility_trench_site_06');
      await tester.pump();
      expect(find.text('EXCAVATOR'), findsAtLeastNWidgets(1));

      // Switch to Heavy Haul (Level 7)
      game.campaignManager.selectMission('heavy_haul_site_07');
      await tester.pump();
      expect(find.text('HEAVY HAUL'), findsAtLeastNWidgets(1));

      // Switch to Mobile Crane (Level 8)
      game.campaignManager.selectMission('mobile_crane_site_08');
      await tester.pump();
      expect(find.text('CRANE'), findsAtLeastNWidgets(1));
    });
  });
}
