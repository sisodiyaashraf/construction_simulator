import 'package:flutter/material.dart';

import '../../game/construction_game.dart';
import '../campaign/campaign_screen.dart';
import '../gameplay/gameplay_screen.dart';
import '../gameplay/loading_screen.dart';
import '../garage/garage_screen.dart';
import '../settings/settings_controller.dart';
import '../settings/settings_screen.dart';
import 'app_theme.dart';
import 'home_screen.dart';
import 'ui_components.dart';

enum AppRoute {
  home,
  campaign,
  garage,
  settings,
  loading,
  gameplay,
}

/// Top-level navigation shell coordinating Home, Campaign, Garage, Settings,
/// Loading, and Gameplay around a single [ConstructionGame] instance.
class AppShell extends StatefulWidget {
  const AppShell({
    required this.game,
    required this.settingsController,
    this.initialRoute = AppRoute.home,
    super.key,
  });

  final ConstructionGame game;
  final SettingsController settingsController;
  final AppRoute initialRoute;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late AppRoute _route = widget.initialRoute;
  AppRoute _settingsReturnRoute = AppRoute.home;
  String? _pendingMissionId;

  void _navigateTo(AppRoute next) {
    setState(() => _route = next);
  }

  void _openSettings({required AppRoute returnTo}) {
    setState(() {
      _settingsReturnRoute = returnTo;
      _route = AppRoute.settings;
    });
  }

  void _launchMission(String missionId) {
    setState(() {
      _pendingMissionId = missionId;
      _route = AppRoute.loading;
    });
  }

  void _resumeSession() {
    setState(() {
      _pendingMissionId = widget.game.campaignManager.selectedMissionId;
      _route = AppRoute.loading;
    });
  }

  void _handleBack() {
    switch (_route) {
      case AppRoute.home:
        break;
      case AppRoute.campaign:
      case AppRoute.garage:
        _navigateTo(AppRoute.home);
      case AppRoute.settings:
        _navigateTo(_settingsReturnRoute);
      case AppRoute.loading:
        _navigateTo(AppRoute.campaign);
      case AppRoute.gameplay:
        if (!widget.game.isGameplayPaused) {
          widget.game.pauseGameplay();
        } else {
          widget.game.resumeGameplay();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return PopScope(
      canPop: _route == AppRoute.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: AnimatedSwitcher(
        duration: reducedMotion
            ? Duration.zero
            : AppDesignTokens.transitionDuration,
        transitionBuilder: reducedMotion
            ? AnimatedSwitcher.defaultTransitionBuilder
            : buildGameScreenTransition,
        child: _buildCurrentScreen(),
      ),
    );
  }

  Widget _buildCurrentScreen() {
    switch (_route) {
      case AppRoute.home:
        return HomeScreen(
          key: const ValueKey('screen_home'),
          game: widget.game,
          onOpenCampaign: () => _navigateTo(AppRoute.campaign),
          onOpenGarage: () => _navigateTo(AppRoute.garage),
          onOpenSettings: () => _openSettings(returnTo: AppRoute.home),
          onResumeGame: _resumeSession,
        );
      case AppRoute.campaign:
        return CampaignScreen(
          key: const ValueKey('screen_campaign'),
          game: widget.game,
          onBack: () => _navigateTo(AppRoute.home),
          onLaunchMission: _launchMission,
        );
      case AppRoute.garage:
        return GarageScreen(
          key: const ValueKey('screen_garage'),
          game: widget.game,
          onBack: () => _navigateTo(AppRoute.home),
          onPlayMission: _launchMission,
        );
      case AppRoute.settings:
        return SettingsScreen(
          key: const ValueKey('screen_settings'),
          game: widget.game,
          settingsController: widget.settingsController,
          onBack: () => _navigateTo(_settingsReturnRoute),
        );
      case AppRoute.loading:
        return LoadingScreen(
          key: ValueKey('screen_loading_${_pendingMissionId ?? 'default'}'),
          game: widget.game,
          targetMissionId: _pendingMissionId,
          onBack: () => _navigateTo(AppRoute.campaign),
          onReady: () => _navigateTo(AppRoute.gameplay),
        );
      case AppRoute.gameplay:
        return GameplayScreen(
          key: const ValueKey('screen_gameplay'),
          game: widget.game,
          onOpenCampaign: () => _navigateTo(AppRoute.campaign),
          onOpenHome: () => _navigateTo(AppRoute.home),
          onOpenSettings: () => _openSettings(returnTo: AppRoute.gameplay),
        );
    }
  }
}
