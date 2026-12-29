import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/features/campaign/campaign_screen.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 19.2 — Modern Campaign, Mission Selection & Briefing UI', () {
    testWidgets('All 30 missions unlocked & selectable in any order; briefing shows real data; PLAY & BACK work; paused vehicles excluded', (tester) async {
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

      // Pre-complete mission 1 to verify save progress is preserved
      final m1 = game.campaignManager.config.missions.first;
      game.campaignManager.onMissionCompleted(
        m1,
        game.missionManager.progress.copyWith(state: MissionState.completed),
      );

      String? launchedMissionId;
      var backCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: CampaignScreen(
            game: game,
            onBack: () => backCalls++,
            onLaunchMission: (id) => launchedMissionId = id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // All 30 missions unlocked and none assigned to paused vehicles
      expect(game.campaignManager.config.missions.length, 30);
      expect(
        game.campaignManager.uiNotifier.value.cards.every((c) => c.entry.unlocked),
        isTrue,
      );
      for (final m in game.campaignManager.config.missions) {
        expect(m.resolvedAssignedVehicle, isNot(VehicleType.backhoeLoader));
        expect(m.resolvedAssignedVehicle, isNot(VehicleType.cementMixer));
      }

      // Filter to CH 4 (25-30) and select Level 30 directly (any-order access)
      await tester.tap(find.byKey(const ValueKey('campaign_chapter_4')));
      await tester.pumpAndSettle();

      final m30 = game.campaignManager.config.missions.last;
      expect(
        find.byKey(ValueKey('campaign_card_${m30.missionId}')),
        findsOneWidget,
      );

      // Tap card -> opens modern Mission Briefing Panel
      await tester.tap(find.byKey(ValueKey('campaign_card_${m30.missionId}')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('campaign_briefing_panel')), findsOneWidget);
      expect(
        find.text('LEVEL ${m30.missionNumber} — MISSION BRIEFING'),
        findsOneWidget,
      );
      expect(find.textContaining('${m30.rewardCoins} COINS'), findsOneWidget);

      // BACK returns to Campaign grid
      await tester.tap(find.byKey(const ValueKey('campaign_briefing_back_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('campaign_grid_view')), findsOneWidget);

      // Re-open briefing for Level 30 and tap PLAY MISSION
      await tester.tap(find.byKey(ValueKey('campaign_card_${m30.missionId}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('campaign_briefing_play_btn')));
      await tester.pump();

      expect(launchedMissionId, m30.missionId);
      expect(backCalls, 0);
      expect(tester.takeException(), isNull);
      game.disposeSession();
    });

    testWidgets('Six-resolution responsive check & visual previews for Campaign & Briefing', (tester) async {
      final outDir = Directory('verification/stage19_2');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final configs = <({String name, Size size, double textScale})>[
        (name: '797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: '800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: '1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: '1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: '2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: '2560x1600', size: const Size(2560, 1600), textScale: 1.0),
      ];

      final m1 = game.campaignManager.config.missions.first;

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
                disableAnimations: true,
              ),
              child: RepaintBoundary(
                key: boundaryKey,
                child: CampaignScreen(
                  key: ValueKey('camp_${c.name}'),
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

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/campaign_${c.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });

        // Open briefing panel and capture at each resolution
        await tester.tap(find.byKey(ValueKey('campaign_card_${m1.missionId}')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/briefing_${c.name}.png')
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
