import 'dart:async';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/config/game_config.dart';
import 'core/constants/game_constants.dart';
import 'game/components/ui/debug_overlay.dart';
import 'game/components/ui/operator_controls_overlay.dart';
import 'game/construction_game.dart';
import 'game/world/terrain/terrain_region_archive.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configure Android full-screen immersive mode
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Lock to landscape orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Flame device configuration helpers
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();

  // Resolve persistent local terrain archive under Android/desktop application documents directory
  final persistentArchive = await resolveDefaultPersistentTerrainArchive();

  runApp(ConstructionSimulatorApp(terrainArchiveBackend: persistentArchive));
}

/// Root widget for Construction Simulator application.
///
/// Defaults to clean Operator Mode (debug overlays hidden until switched),
/// resets held touch inputs automatically if the app loses focus, and flushes
/// pending terrain archive writes safely on pause/exit.
class ConstructionSimulatorApp extends StatefulWidget {
  const ConstructionSimulatorApp({super.key, this.terrainArchiveBackend});

  final TerrainRegionArchiveBackend? terrainArchiveBackend;

  @override
  State<ConstructionSimulatorApp> createState() =>
      _ConstructionSimulatorAppState();
}

class _ConstructionSimulatorAppState extends State<ConstructionSimulatorApp>
    with WidgetsBindingObserver {
  late final ConstructionGame _game = ConstructionGame(
    terrainArchiveBackend: widget.terrainArchiveBackend,
    config: const GameConfig(
      showDebugOverlay: false,
      developerDebugMode: false,
      showOperatorControls: true,
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _game.releaseAllInputs();
      unawaited(_game.saveAndFlushTerrainArchive());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _game.releaseAllInputs();
    unawaited(_game.saveAndFlushTerrainArchive());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Construction Simulator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        useMaterial3: true,
      ),
      home: Scaffold(
        body: GameWidget<ConstructionGame>(
          game: _game,
          overlayBuilderMap: {
            GameConstants.operatorOverlayKey: (context, game) {
              return OperatorControlsOverlayWidget(game: game);
            },
            GameConstants.debugOverlayKey: (context, game) {
              return DebugOverlayWidget(game: game);
            },
          },
          initialActiveOverlays: const [GameConstants.operatorOverlayKey],
        ),
      ),
    );
  }
}
