import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deterministically waits for [ConstructionGame.world] to finish hydrating.
///
/// `ConstructionWorld.onLoad` awaits five asynchronous archive hydrations before
/// it sets `isReady`. Under parallel test load those real file I/O futures can
/// take longer than any fixed number of pump iterations, so the wait is driven
/// by the world's own readiness signal ([ConstructionWorld.readyFuture]) rather
/// than an arbitrary iteration budget. Frames are still pumped so Flame can
/// mount world components between async steps, and [timeout] only acts as a
/// hang guard (never as the expected completion path).
Future<void> pumpUntilWorldReady(
  WidgetTester tester,
  ConstructionGame game, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!game.world.isReady) {
    if (DateTime.now().isAfter(deadline)) {
      fail(
        'ConstructionWorld did not become ready within $timeout '
        '(archive hydration or component mounting never completed).',
      );
    }
    // Yield to real async I/O so file-backed archives can finish hydrating.
    await tester.runAsync(() async {
      await Future.any<void>([
        game.world.readyFuture,
        Future<void>.delayed(const Duration(milliseconds: 5)),
      ]);
    });
    // Let Flame pump its mounting/update cycle in between async steps.
    await tester.pump(const Duration(milliseconds: 16));
  }
}
