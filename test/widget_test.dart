import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'DebugOverlayWidget mounts, toggles modular rig, and drives sliders',
    (WidgetTester tester) async {
      final game = ConstructionGame(autoPreload: false);
      await game.onLoad();
      await game.world.onLoad();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(children: [DebugOverlayWidget(game: game)]),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('CONSTRUCTION SIMULATOR (STAGE 14.1 RIGGING)'),
        findsOneWidget,
      );
      expect(find.text('Show Pivots'), findsOneWidget);
      expect(find.text('Show Hyd'), findsOneWidget);
      expect(find.text('Show Ground'), findsOneWidget);
      expect(find.text('Show Rig Info'), findsOneWidget);
      expect(find.text('Fallback Img'), findsOneWidget);
      expect(find.byType(Slider), findsNWidgets(4));

      // Toggle pivots
      await tester.tap(find.text('Show Pivots'));
      await tester.pump();
      expect(game.config.showDebugPivots, isTrue);
      expect(find.text('Hide Pivots'), findsOneWidget);

      // Toggle hydraulic markers
      await tester.tap(find.text('Show Hyd'));
      await tester.pump();
      expect(game.config.showHydraulicMarkers, isTrue);
      expect(find.text('Hide Hyd'), findsOneWidget);

      // Toggle rigging info
      await tester.tap(find.text('Show Rig Info'));
      await tester.pump();
      expect(game.config.showRiggingDebugInfo, isTrue);
      expect(find.text('Hide Rig Info'), findsOneWidget);

      // Drag boom slider (second slider) and verify pose updates
      final sliders = find.byType(Slider);
      await tester.drag(sliders.at(1), const Offset(40.0, 0.0));
      await tester.pump();
      expect(game.config.rigPose.boomAngleDeg, isNot(-35.0));

      // Reset pose via RESET POSE button
      await tester.tap(find.text('RESET POSE'));
      await tester.pump();
      expect(game.config.rigPose.boomAngleDeg, -35.0);

      // Toggle Fallback Img mode hides rigging sliders
      await tester.tap(find.text('Fallback Img'));
      await tester.pump();
      expect(game.config.useCompleteFallback, isTrue);
      expect(find.text('Articulated Rig'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);

      // Collapse debug overlay
      await tester.tap(find.text('HIDE'));
      await tester.pump();
      expect(find.text('DEBUG'), findsOneWidget);

      game.onDispose();
    },
  );
}
