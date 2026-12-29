import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/monetization/ad_config.dart';
import 'package:construction_simulator/core/monetization/ad_provider.dart';
import 'package:construction_simulator/core/monetization/consent_service.dart';
import 'package:construction_simulator/core/monetization/monetization_service.dart';
import 'package:construction_simulator/features/gameplay/gameplay_screen.dart';
import 'package:construction_simulator/features/gameplay/loading_screen.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Infinite Loading Fix & Animated Excavator Loader', () {
    testWidgets('Fresh startup from Home -> Campaign -> Loading -> Gameplay without pre-calling world.onLoad()', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final monetization = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(shouldThrow: true),
        sdkGateway: MockAdSdkGateway(shouldThrowOnInit: true),
      );
      unawaited(monetization.initialize());

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: monetization,
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
        ),
      );
      final settings = SettingsController();

      // Notice: world.onLoad() has NOT been called yet (real showHomeOnLaunch flow).
      expect(game.world.isReady, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.home,
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('screen_home')), findsOneWidget);

      await tester.tap(find.text('PLAY CAMPAIGN'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);

      await tester.tap(find.text('PLAY').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      // LoadingScreen must finish and transition into GameplayScreen without deadlocking
      expect(find.byType(GameplayScreen), findsOneWidget);
      expect(find.byType(LoadingScreen), findsNothing);
      expect(tester.takeException(), isNull);

      monetization.dispose();
      settings.dispose();
      game.disposeSession();
    });

    testWidgets('LoadingScreen shows animated excavator, LOADING GAME..., and handles recoverable vs critical errors', (tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      final pending = Completer<void>();
      game.environmentV21PreloadFuture = pending.future;

      var readyCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: LoadingScreen(
            game: game,
            targetMissionId: 'foundation_excavation_01',
            onBack: () {},
            onReady: () => readyCalls++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('loading_excavator_anim')), findsOneWidget);
      expect(find.byKey(const ValueKey('loading_heading_text')), findsOneWidget);
      expect(find.text('LOADING GAME...'), findsOneWidget);

      // Advance animation smoothly
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(readyCalls, 0);

      // Complete loading -> single transition to ready
      pending.complete();
      await tester.pump();
      expect(readyCalls, 1);

      // Critical failure shows BACK without RETRY
      final critGame = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      final critCompleter = Completer<void>();
      critGame.environmentV21PreloadFuture = critCompleter.future;

      await tester.pumpWidget(
        MaterialApp(
          home: LoadingScreen(
            key: const ValueKey('crit_loading'),
            game: critGame,
            targetMissionId: 'foundation_excavation_01',
            onBack: () {},
            onReady: () {},
          ),
        ),
      );
      await tester.pump();
      critCompleter.completeError(UnsupportedError('Corrupt critical asset'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const ValueKey('loading_error_text')), findsOneWidget);
      expect(find.byKey(const ValueKey('loading_btn_back')), findsOneWidget);
      expect(find.byKey(const ValueKey('loading_btn_retry')), findsNothing);

      game.disposeSession();
      critGame.disposeSession();
    });

    testWidgets('Six-resolution responsive check for LoadingScreen with animated excavator', (tester) async {
      final outDir = Directory('verification/loading_fix');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final configs = <({String name, Size size, double textScale})>[
        (name: 'loading_797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: 'loading_800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: 'loading_1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: 'loading_1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: 'loading_2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: 'loading_2560x1600', size: const Size(2560, 1600), textScale: 1.0),
      ];

      for (final c in configs) {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        final completer = Completer<void>();
        game.environmentV21PreloadFuture = completer.future;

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
                child: LoadingScreen(
                  game: game,
                  targetMissionId: 'foundation_excavation_01',
                  onBack: () {},
                  onReady: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('loading_excavator_anim')), findsOneWidget);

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

        completer.complete();
        await tester.pump();
        game.disposeSession();
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
