import 'dart:async';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/config/game_config.dart';
import 'core/constants/game_constants.dart';
import 'core/monetization/ad_config.dart';
import 'core/monetization/monetization_service.dart';
import 'features/gameplay/pause_overlay.dart';
import 'features/home/app_shell.dart';
import 'features/settings/settings_controller.dart';
import 'game/components/ui/debug_overlay.dart';
import 'game/components/ui/operator_controls_overlay.dart';
import 'game/construction_game.dart';
import 'game/missions/campaign_archive.dart';
import 'game/missions/mission_archive.dart';
import 'game/overlays/mission_briefing_overlay.dart';
import 'game/overlays/mission_completed_overlay.dart';
import 'game/overlays/mission_hud_overlay.dart';
import 'game/overlays/mission_selection_overlay.dart';
import 'game/world/terrain/soil_state_archive.dart';
import 'game/world/terrain/terrain_region_archive.dart';
import 'game/world/terrain/world_state_archive.dart';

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

  // Resolve persistent local terrain, soil, world-state, mission, and campaign archives
  final persistentArchive = await resolveDefaultPersistentTerrainArchive();
  final persistentSoilArchive = await resolveDefaultPersistentSoilStateArchive(
    overrideDirectory: persistentArchive?.directory,
  );
  final persistentWorldArchive = await resolveDefaultPersistentWorldStateArchive(
    overrideDirectory: persistentArchive?.directory,
  );
  final persistentMissionArchive = await resolveDefaultPersistentMissionArchive(
    overrideDirectory: persistentArchive?.directory,
  );
  final persistentCampaignArchive =
      await resolveDefaultPersistentCampaignArchive(
    overrideDirectory: persistentArchive?.directory,
  );
  final settingsController = SettingsController(
    storageDirectory: persistentArchive?.directory,
  );
  await settingsController.initialize();

  runApp(
    ConstructionSimulatorApp(
      terrainArchiveBackend: persistentArchive,
      soilStateArchiveBackend: persistentSoilArchive,
      worldStateArchiveBackend: persistentWorldArchive,
      missionArchiveBackend: persistentMissionArchive,
      campaignArchiveBackend: persistentCampaignArchive,
      settingsController: settingsController,
      showHomeOnLaunch: true,
      enableMonetizationSdk: true,
    ),
  );
}

/// Root widget for Construction Simulator application.
///
/// Defaults to clean Operator Mode (debug overlays hidden until switched),
/// resets held touch inputs automatically if the app loses focus, and flushes
/// pending terrain, soil, campaign, mission, and world archive writes safely on pause/exit.
class ConstructionSimulatorApp extends StatefulWidget {
  const ConstructionSimulatorApp({
    super.key,
    this.terrainArchiveBackend,
    this.soilStateArchiveBackend,
    this.worldStateArchiveBackend,
    this.missionArchiveBackend,
    this.campaignArchiveBackend,
    this.settingsController,
    this.showHomeOnLaunch = false,
    this.enableMonetizationSdk = false,
  });

  final TerrainRegionArchiveBackend? terrainArchiveBackend;
  final SoilStateArchiveBackend? soilStateArchiveBackend;
  final WorldStateArchiveBackend? worldStateArchiveBackend;
  final MissionArchiveBackend? missionArchiveBackend;
  final CampaignArchiveBackend? campaignArchiveBackend;
  final SettingsController? settingsController;
  final bool showHomeOnLaunch;
  final bool enableMonetizationSdk;

  @override
  State<ConstructionSimulatorApp> createState() =>
      _ConstructionSimulatorAppState();
}

class _ConstructionSimulatorAppState extends State<ConstructionSimulatorApp>
    with WidgetsBindingObserver {
  late final SettingsController _settingsController =
      widget.settingsController ?? SettingsController();

  late final MonetizationService _monetizationService = MonetizationService(
    config: AdConfig.fromEnvironment(),
  );

  late final ConstructionGame _game = ConstructionGame(
    deferSecondaryVehiclePreload: true,
    monetizationService: _monetizationService,
    terrainArchiveBackend: widget.terrainArchiveBackend,
    soilStateArchiveBackend: widget.soilStateArchiveBackend,
    worldStateArchiveBackend: widget.worldStateArchiveBackend,
    missionArchiveBackend: widget.missionArchiveBackend,
    campaignArchiveBackend: widget.campaignArchiveBackend,
    config: _settingsController.settings.applyToConfig(
      const GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.enableMonetizationSdk) {
      unawaited(_monetizationService.initialize());
    }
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
    _monetizationService.dispose();
    _game.disposeSession();
    if (widget.settingsController == null) {
      _settingsController.dispose();
    }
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
      home: widget.showHomeOnLaunch
          ? AppShell(
              game: _game,
              settingsController: _settingsController,
              initialRoute: AppRoute.home,
            )
          : Scaffold(
              body: GameWidget<ConstructionGame>(
                game: _game,
                overlayBuilderMap: {
                  GameConstants.operatorOverlayKey: (context, game) {
                    return OperatorControlsOverlayWidget(game: game);
                  },
                  GameConstants.missionHudOverlayKey: (context, game) {
                    return MissionHudOverlayWidget(game: game);
                  },
                  GameConstants.missionBriefingOverlayKey: (context, game) {
                    return MissionBriefingOverlayWidget(game: game);
                  },
                  GameConstants.missionCompletedOverlayKey: (context, game) {
                    return MissionCompletedOverlayWidget(game: game);
                  },
                  GameConstants.missionSelectionOverlayKey: (context, game) {
                    return MissionSelectionOverlayWidget(game: game);
                  },
                  GameConstants.debugOverlayKey: (context, game) {
                    return DebugOverlayWidget(game: game);
                  },
                  GameConstants.pauseOverlayKey: (context, game) {
                    return PauseOverlayWidget(
                      game: game,
                      onOpenCampaign: game.campaignManager.openSelection,
                      onOpenHome: game.resumeGameplay,
                    );
                  },
                },
                initialActiveOverlays: const [
                  GameConstants.operatorOverlayKey,
                  GameConstants.missionHudOverlayKey,
                  GameConstants.missionBriefingOverlayKey,
                ],
              ),
            ),
    );
  }
}
