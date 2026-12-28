import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/features/campaign/campaign_screen.dart';
import 'package:construction_simulator/features/gameplay/loading_screen.dart';
import 'package:construction_simulator/features/garage/garage_screen.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
) async {
  final boundary = boundaryKey.currentContext!.findRenderObject()!
      as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final img = await boundary.toImage(pixelRatio: 1.0);
    return img.toByteData(format: ui.ImageByteFormat.png);
  });
  final file = File('verification/stage18_8_1/$filename');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.8.1 — Responsive UI Defect Remediation', () {
    testWidgets(
      'D-18.8-01: LoadingScreen error/retry & normal state have zero overflow at 797x360 (1.0x, 1.35x, 1.5x), 800x400, 1280x720, 2392x1080',
      (tester) async {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        const viewports = <(Size, double, double)>[
          (Size(797, 360), 3.0, 1.0),
          (Size(797, 360), 3.0, 1.35),
          (Size(797, 360), 3.0, 1.5),
          (Size(800, 400), 2.0, 1.35),
          (Size(1280, 720), 1.5, 1.15),
          (Size(2392, 1080), 1.0, 1.0),
        ];

        for (final (size, dpr, scale) in viewports) {
          tester.view.physicalSize = size * dpr;
          tester.view.devicePixelRatio = dpr;
          final key = GlobalKey();
          final failCompleter = Completer<void>();
          game.environmentV21PreloadFuture = failCompleter.future;

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: dpr,
                  textScaler: TextScaler.linear(scale),
                ),
                child: RepaintBoundary(
                  key: key,
                  child: LoadingScreen(
                    game: game,
                    targetMissionId: 'foundation_excavation_01',
                    onReady: () {},
                    onBack: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          failCompleter.completeError(
            StateError('Simulated asset readiness failure for responsive audit'),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('loading_error_text')), findsOneWidget);
          expect(find.byKey(const ValueKey('loading_btn_retry')), findsOneWidget);
          expect(find.byKey(const ValueKey('loading_btn_back')), findsOneWidget);

          if (size == const Size(797, 360) && scale == 1.5) {
            await _capture(tester, key, 'loading_error_797x360_150pct.png');
          }

          // Ensure RETRY button is accessible (scroll into view if needed) and works
          game.environmentV21PreloadFuture = Future<void>.value();
          await tester.ensureVisible(
            find.byKey(const ValueKey('loading_btn_retry')),
          );
          await tester.tap(find.byKey(const ValueKey('loading_btn_retry')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );

    testWidgets(
      'D-18.8-03: GarageScreen adapts showcase height cleanly at 797x360 (1.5x) and 2560x1600 (1.35x)',
      (tester) async {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        for (final (size, dpr, scale, slug) in [
          (const Size(797, 360), 3.0, 1.5, 'garage_797x360.png'),
          (const Size(2560, 1600), 2.0, 1.35, 'garage_2560x1600.png'),
        ]) {
          tester.view.physicalSize = size * dpr;
          tester.view.devicePixelRatio = dpr;
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: dpr,
                  textScaler: TextScaler.linear(scale),
                ),
                child: RepaintBoundary(
                  key: key,
                  child: GarageScreen(
                    game: game,
                    onBack: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await _capture(tester, key, slug);
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );

    testWidgets(
      'D-18.8-04: CampaignScreen adapts grid columns across 797x360, 1280x720, and 2560x1600 with all 30 unlocked',
      (tester) async {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        for (final (size, dpr, scale, expectedCols, slug) in [
          (const Size(797, 360), 3.0, 1.35, 2, 'campaign_797x360.png'),
          (const Size(1280, 720), 1.5, 1.0, 4, null),
          (const Size(2560, 1600), 2.0, 1.35, 5, 'campaign_2560x1600.png'),
        ]) {
          tester.view.physicalSize = size * dpr;
          tester.view.devicePixelRatio = dpr;
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: dpr,
                  textScaler: TextScaler.linear(scale),
                ),
                child: RepaintBoundary(
                  key: key,
                  child: CampaignScreen(
                    game: game,
                    onBack: () {},
                    onLaunchMission: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final grid = tester.widget<GridView>(find.byType(GridView));
          final delegate =
              grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
          expect(delegate.crossAxisCount, expectedCols);
          expect(game.campaignUiNotifier.value.totalMissions, 30);

          if (slug != null) {
            await _capture(tester, key, slug);
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );

    testWidgets(
      'D-18.8-02: MissionHudOverlayWidget stays compact at 797x360 without clipping',
      (tester) async {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        tester.view.physicalSize = const Size(797, 360) * 3.0;
        tester.view.devicePixelRatio = 3.0;
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(797, 360),
                devicePixelRatio: 3.0,
              ),
              child: Scaffold(
                body: RepaintBoundary(
                  key: key,
                  child: Stack(
                    children: [
                      Container(color: const Color(0xFF8AB4F8)),
                      MissionHudOverlayWidget(game: game),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final hudRect = tester.getRect(find.byType(MissionHudOverlayWidget));
        expect(hudRect.height, lessThan(220.0));
        await _capture(tester, key, 'mission_hud_797x360.png');

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );
  });
}
