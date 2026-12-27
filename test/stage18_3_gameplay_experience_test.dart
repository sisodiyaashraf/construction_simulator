import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ConstructionGame> createGame({bool soundEnabled = false}) async {
    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      config: GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
        soundEnabled: soundEnabled,
      ),
    );
    await game.world.onLoad();
    return game;
  }

  group('Stage 18.3 — Gameplay Experience, Presentation & Progression Feedback', () {
    testWidgets('Briefing displays real vehicle, site, ordered objectives, and reward', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createGame();
      game.campaignManager.selectMission('utility_trench_site_06', openBriefingPanel: true);

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: SettingsController(),
            initialRoute: AppRoute.gameplay,
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text(VehicleRegistry.definitionForType(VehicleType.excavator).displayName),
        findsOneWidget,
      );
      expect(
        find.text(game.missionManager.config.environment.displayName),
        findsOneWidget,
      );
      expect(find.text('• 1. Break Utility Slab'), findsOneWidget);
      expect(find.text('• 2. Excavate & Dispose Trench Soil'), findsOneWidget);
      expect(find.text('• 3. Grapple & Lay Conduit Pipe'), findsOneWidget);
      expect(find.text('3000 COINS'), findsOneWidget);
    });

    testWidgets('Objective HUD updates from tracker and completion grants reward exactly once', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createGame();
      game.campaignManager.selectMission('utility_trench_site_06', openBriefingPanel: false);
      game.missionManager.startMission();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: SettingsController(),
            initialRoute: AppRoute.gameplay,
          ),
        ),
      );
      await tester.pump();

      // Complete objective 1
      game.missionManager.recordDebrisClear(
        objectId: 'm6_slab_01',
        objectType: 'concreteRubble',
        worldX: 1800.0,
      );
      await tester.pump();
      expect(
        game.missionManager.mission.objectiveTracker.isObjectiveCompleted('m6_obj_1_break'),
        isTrue,
      );

      // Complete objective 2 and 3
      game.missionManager.recordDig(
        const TerrainDigResult(
          validDig: true,
          removedVolume: 3000.0,
          sampleDeltas: [
            TerrainSampleDelta(
              worldX: 2400.0,
              stepWidth: 10.0,
              removedVolume: 3000.0,
              depthAfter: 60.0,
            ),
          ],
        ),
      );
      game.missionManager.recordPickup(objectId: 'm6_pipe_01', objectType: 'concretePipe', worldX: 1375.0);
      game.missionManager.recordPrecisionPlace(objectId: 'm6_pipe_01', objectType: 'concretePipe', worldX: 2400.0);
      await tester.pump();

      expect(game.campaignManager.walletBalance, 3000);
      expect(find.text('MISSION COMPLETED'), findsOneWidget);
      expect(find.byKey(const ValueKey('mission_btn_completed_home')), findsOneWidget);
      expect(find.byKey(const ValueKey('mission_btn_replay')), findsOneWidget);

      // Replay must not duplicate reward
      await tester.tap(find.byKey(const ValueKey('mission_btn_replay')));
      await tester.pump();
      expect(game.campaignManager.walletBalance, 3000);
      expect(game.missionManager.progress.rewardClaimed, isFalse);
    });

    testWidgets('Campaign shows 30/30 mastered banner when all 30 missions completed and keeps all unlocked', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createGame();
      final allMissions = game.campaignManager.config.missions;
      expect(allMissions.length, 30);

      for (final m in allMissions) {
        game.campaignManager.selectMission(m.missionId, openBriefingPanel: false);
        game.missionManager.startMission();
        game.campaignManager.onMissionCompleted(
          m,
          game.missionManager.progress.copyWith(state: MissionState.completed),
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: SettingsController(),
            initialRoute: AppRoute.campaign,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('campaign_all_completed_banner')), findsOneWidget);
      for (final m in allMissions) {
        expect(game.campaignManager.isMissionUnlocked(m.missionId), isTrue);
      }
      expect(VehicleRegistry.definitionForType(VehicleType.backhoeLoader).isCampaignEnabled, isFalse);
      expect(VehicleRegistry.definitionForType(VehicleType.cementMixer).isCampaignEnabled, isFalse);
    });

    testWidgets('Stage 18.3 — Capture visual previews for briefing, HUD, completion, campaign & all 5 vehicle controls', (
      WidgetTester tester,
    ) async {
      final game = await createGame();
      final settings = SettingsController();

      Future<void> snap(String file, Widget child, Size size) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: child));
        await tester.pump();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../verification/stage18_3/$file'),
        );
      }

      const std = Size(1280, 720);

      // 1. Mission Briefing (Level 6 Excavator)
      game.campaignManager.selectMission('utility_trench_site_06', openBriefingPanel: true);
      await snap(
        '01_mission_briefing.png',
        AppShell(key: const ValueKey('s183_brief'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      // 2. HUD Active Objective
      game.missionManager.startMission();
      await snap(
        '02_hud_active_objective.png',
        AppShell(key: const ValueKey('s183_hud1'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      // 3. HUD Completed Objective
      game.missionManager.recordDebrisClear(
        objectId: 'm6_slab_01',
        objectType: 'concreteRubble',
        worldX: 1800.0,
      );
      await snap(
        '03_hud_completed_objective.png',
        AppShell(key: const ValueKey('s183_hud2'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      // 4. Mission Completed
      game.missionManager.recordDig(
        const TerrainDigResult(
          validDig: true,
          removedVolume: 3000.0,
          sampleDeltas: [
            TerrainSampleDelta(
              worldX: 2400.0,
              stepWidth: 10.0,
              removedVolume: 3000.0,
              depthAfter: 60.0,
            ),
          ],
        ),
      );
      game.missionManager.recordPickup(objectId: 'm6_pipe_01', objectType: 'concretePipe', worldX: 1375.0);
      game.missionManager.recordPrecisionPlace(objectId: 'm6_pipe_01', objectType: 'concretePipe', worldX: 2400.0);
      await snap(
        '04_mission_completed.png',
        AppShell(key: const ValueKey('s183_done'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      // 5. Campaign Partially Completed
      await snap(
        '05_campaign_partial.png',
        AppShell(key: const ValueKey('s183_camp_part'), game: game, settingsController: settings, initialRoute: AppRoute.campaign),
        std,
      );

      // 6. Vehicle-specific controls for all 5 active vehicle types
      final vehicleSamples = <String, String>{
        '07a_controls_excavator.png': 'utility_trench_site_06',
        '07b_controls_dump_truck.png': 'dump_truck_site_04',
        '07c_controls_telehandler.png': 'telehandler_site_05',
        '07d_controls_heavy_haul.png': 'heavy_haul_site_07',
        '07e_controls_mobile_crane.png': 'mobile_crane_site_08',
      };
      for (final entry in vehicleSamples.entries) {
        game.campaignManager.selectMission(entry.value, openBriefingPanel: false);
        game.missionManager.startMission();
        await snap(
          entry.key,
          AppShell(key: ValueKey('s183_${entry.key}'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
          std,
        );
      }

      // 7. Compact landscape (797x360)
      game.campaignManager.selectMission('utility_trench_site_06', openBriefingPanel: false);
      await snap(
        '08_compact_797x360.png',
        AppShell(key: const ValueKey('s183_compact'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        const Size(797, 360),
      );

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
