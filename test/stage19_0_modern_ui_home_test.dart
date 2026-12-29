import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/home/home_screen.dart';
import 'package:construction_simulator/features/home/ui_components.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_archive.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 19.0 — Modern UI Foundation & Main Menu Redesign', () {
    testWidgets('HomeScreen renders modern UI, staggered entrance, wallet animation, press feedback, and navigation', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final archive = MemoryCampaignArchive();
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        campaignArchiveBackend: archive,
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
        ),
      );
      await game.world.onLoad();
      final settings = SettingsController();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.home,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('CONSTRUCTION SIMULATOR'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_play_campaign')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_garage')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_settings_card')), findsOneWidget);
      expect(find.byType(AnimatedWalletBadge), findsOneWidget);
      expect(find.byType(AnimatedIndustrialProgress), findsOneWidget);

      // Wallet update animates cleanly
      final m1 = game.campaignManager.config.missions.first;
      game.campaignManager.onMissionCompleted(
        m1,
        game.missionManager.progress.copyWith(state: MissionState.completed),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('${m1.rewardCoins} COINS'), findsOneWidget);

      // Navigate to Garage and back
      await tester.tap(find.byKey(const ValueKey('home_btn_garage')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('screen_garage')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('screen_btn_back')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('screen_home')), findsOneWidget);

      // Navigate to Campaign
      await tester.tap(find.byKey(const ValueKey('home_btn_play_campaign')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);

      expect(tester.takeException(), isNull);
      settings.dispose();
      game.disposeSession();
    });

    testWidgets('Reduced motion disables continuous ambient animation safely', (tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(1280, 720),
              disableAnimations: true,
            ),
            child: HomeScreen(
              game: game,
              onOpenCampaign: () {},
              onOpenGarage: () {},
              onOpenSettings: () {},
              onResumeGame: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CONSTRUCTION SIMULATOR'), findsOneWidget);
      expect(tester.takeException(), isNull);
      game.disposeSession();
    });

    testWidgets('Six-resolution responsive check & visual previews for redesigned HomeScreen', (tester) async {
      final outDir = Directory('verification/stage19_0');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final configs = <({String name, Size size, double textScale})>[
        (name: 'home_797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: 'home_800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: 'home_1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: 'home_1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: 'home_2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: 'home_2560x1600', size: const Size(2560, 1600), textScale: 1.0),
      ];

      for (final c in configs) {
        tester.view.physicalSize = c.size;
        tester.view.devicePixelRatio = 1.0;
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: c.size,
                textScaler: TextScaler.linear(c.textScale),
              ),
              child: RepaintBoundary(
                key: boundaryKey,
                child: HomeScreen(
                  game: game,
                  onOpenCampaign: () {},
                  onOpenGarage: () {},
                  onOpenSettings: () {},
                  onResumeGame: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/${c.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      game.disposeSession();
    });
  });
}
