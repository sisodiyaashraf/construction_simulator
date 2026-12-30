import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/features/gameplay/pause_overlay.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/features/settings/settings_screen.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 19.4 — Modern Settings, Pause Menu & Player Experience', () {
    testWidgets('Settings toggles persist, confirmation dialogs work, and reduced motion succeeds', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final tempDir = Directory.systemTemp.createTempSync('stage19_4_settings_');
      addTearDown(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        try {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        } catch (_) {}
      });

      final settings = SettingsController(storageDirectory: tempDir);
      await tester.runAsync(() => settings.initialize());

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
            child: SettingsScreen(
              game: game,
              settingsController: settings,
              onBack: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Toggle Sound Effects ON and FPS ON
      await tester.tap(find.byKey(const ValueKey('settings_switch_sound')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_switch_fps')));
      await tester.pumpAndSettle();

      expect(settings.settings.soundEnabled, isTrue);
      expect(settings.settings.showFps, isTrue);

      // Verify persistence across new SettingsController instance
      final reloaded = SettingsController(storageDirectory: tempDir);
      await tester.runAsync(() async {
        await settings.updateSettings(settings.settings);
        await reloaded.initialize();
      });
      expect(reloaded.settings.soundEnabled, isTrue);
      expect(reloaded.settings.showFps, isTrue);
      reloaded.dispose();

      // Reset settings via modern confirmation dialog
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_btn_reset_settings')),
      );
      await tester.tap(
        find.byKey(const ValueKey('settings_btn_reset_settings')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings_confirm_reset_settings_btn')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('settings_confirm_reset_settings_btn')),
      );
      await tester.pumpAndSettle();

      expect(settings.settings.soundEnabled, isFalse);
      expect(settings.settings.showFps, isFalse);

      expect(tester.takeException(), isNull);
      settings.dispose();
      game.disposeSession();
    });

    testWidgets('PauseOverlay displays mission info, restart confirmation, and navigation', (tester) async {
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
      game.missionManager.startMission();
      game.pauseGameplay();

      var campaignCalls = 0;
      var settingsCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PauseOverlayWidget(
              game: game,
              onOpenCampaign: () => campaignCalls++,
              onOpenHome: () {},
              onOpenSettings: () => settingsCalls++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('GAME PAUSED'), findsOneWidget);
      expect(find.textContaining('% COMPLETE'), findsOneWidget);

      // Restart confirmation dialog
      await tester.tap(find.byKey(const ValueKey('pause_btn_restart')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('pause_confirm_restart_btn')),
        findsOneWidget,
      );
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(game.isGameplayPaused, isTrue);

      await tester.tap(find.byKey(const ValueKey('pause_btn_settings')));
      await tester.pump();
      expect(settingsCalls, 1);

      await tester.tap(find.byKey(const ValueKey('pause_btn_campaign')));
      await tester.pump();
      expect(campaignCalls, 1);
      expect(game.isGameplayPaused, isFalse);

      expect(tester.takeException(), isNull);
      game.disposeSession();
    });

    testWidgets('Six-resolution responsive previews for Settings & PauseOverlay', (tester) async {
      final outDir = Directory('verification/stage19_4');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      final settings = SettingsController();

      final configs = <({String name, Size size, double textScale})>[
        (name: '797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: '800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: '1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: '1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: '2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: '2560x1600', size: const Size(2560, 1600), textScale: 1.0),
      ];

      for (final c in configs) {
        tester.view.physicalSize = c.size;
        tester.view.devicePixelRatio = 1.0;

        // Settings
        final settingsKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: c.size,
                textScaler: TextScaler.linear(c.textScale),
              ),
              child: RepaintBoundary(
                key: settingsKey,
                child: SettingsScreen(
                  game: game,
                  settingsController: settings,
                  onBack: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final boundary = settingsKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/settings_${c.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });

        // Pause
        final pauseKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: c.size,
                textScaler: TextScaler.linear(c.textScale),
              ),
              child: RepaintBoundary(
                key: pauseKey,
                child: Scaffold(
                  body: PauseOverlayWidget(
                    game: game,
                    onOpenCampaign: () {},
                    onOpenHome: () {},
                    onOpenSettings: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final boundary = pauseKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/pause_${c.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      settings.dispose();
      game.disposeSession();
    });
  });
}
