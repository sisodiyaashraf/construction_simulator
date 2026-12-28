import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/gameplay/loading_screen.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Stage 18.2.1 — Render and capture all 7 Stage 18.2 screens', (
    WidgetTester tester,
  ) async {
    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      config: const GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
      ),
    );
    await game.world.onLoad();
    // Realistic state: mission started so Home shows Resume, 1250 coins in wallet
    game.campaignManager.selectMission('utility_trench_site_06');
    game.missionManager.startMission();
    final settings = SettingsController();

    Future<void> capture(String filename, Widget child, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: child,
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          if (!element.mounted) continue;
          final img = element.widget as Image;
          await precacheImage(
            img.image,
            element,
            onError: (_, _) {},
          );
        }
      });
      await tester.pump();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../verification/stage18_2_1/$filename'),
      );
    }

    const std = Size(1280, 720);

    await capture(
      '01_home.png',
      AppShell(key: const ValueKey('p_home'), game: game, settingsController: settings, initialRoute: AppRoute.home),
      std,
    );
    await capture(
      '02_garage.png',
      AppShell(key: const ValueKey('p_garage'), game: game, settingsController: settings, initialRoute: AppRoute.garage),
      std,
    );
    await capture(
      '03a_campaign_all.png',
      AppShell(key: const ValueKey('p_camp'), game: game, settingsController: settings, initialRoute: AppRoute.campaign),
      std,
    );
    await tester.tap(find.byKey(const ValueKey('campaign_chapter_4')));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../verification/stage18_2_1/03b_campaign_ch4.png'),
    );
    await capture(
      '04_settings.png',
      AppShell(key: const ValueKey('p_settings'), game: game, settingsController: settings, initialRoute: AppRoute.settings),
      std,
    );
    await capture(
      '05_loading.png',
      LoadingScreen(
        game: game,
        targetMissionId: 'utility_trench_site_06',
        onReady: () {},
      ),
      std,
    );
    await capture(
      '06_gameplay_hud.png',
      AppShell(key: const ValueKey('p_gameplay'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
      std,
    );
    game.pauseGameplay();
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../verification/stage18_2_1/07_pause.png'),
    );
    game.resumeGameplay();
    await capture(
      '08_gameplay_hud_compact_797x360.png',
      AppShell(key: const ValueKey('p_compact'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
      const Size(797, 360),
    );

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
