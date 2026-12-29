import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../../game/missions/mission_state.dart';
import 'app_theme.dart';
import 'ui_components.dart';

/// Stage 19.0 redesigned Home Screen for Construction Simulator.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.game,
    required this.onOpenCampaign,
    required this.onOpenGarage,
    required this.onOpenSettings,
    required this.onResumeGame,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback onOpenCampaign;
  final VoidCallback onOpenGarage;
  final VoidCallback onOpenSettings;
  final VoidCallback onResumeGame;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: AppDesignTokens.entranceDuration,
  );

  late final AnimationController _ambientController = AnimationController(
    vsync: this,
    duration: AppDesignTokens.parallaxDuration,
  );

  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _entranceController.forward();
    _ambientController.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnims = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnims != _reducedMotion) {
      _reducedMotion = disableAnims;
      if (_reducedMotion) {
        _entranceController.value = 1.0;
        _ambientController.stop();
      } else {
        if (!_ambientController.isAnimating) {
          _ambientController.repeat();
        }
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: ValueListenableBuilder<CampaignUiState>(
          valueListenable: widget.game.campaignUiNotifier,
          builder: (context, ui, _) {
            final attempt = ui.progress.activeAttemptProgress;
            final hasResumable =
                attempt.missionStarted &&
                attempt.state != MissionState.completed;
            final activeMission = ui.config.registry.findById(
              ui.selectedMissionId,
            );
            final campaignProgress = ui.totalMissions > 0
                ? ui.completedCount / ui.totalMissions
                : 0.0;

            return Column(
              children: [
                AppScreenHeader(
                  title: 'CONSTRUCTION SIMULATOR',
                  subtitle:
                      'OPERATOR PROFILE • ${ui.completedCount}/${ui.totalMissions} MISSIONS COMPLETED',
                  walletBalance: ui.walletBalance,
                  trailing: IconButton(
                    key: const ValueKey('home_btn_settings'),
                    onPressed: widget.onOpenSettings,
                    tooltip: 'Settings',
                    icon: const Icon(
                      Icons.settings,
                      color: AppUiPalette.textPrimary,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: AppUiPalette.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppDesignTokens.radiusSm),
                        side:
                            const BorderSide(color: AppUiPalette.borderSubtle),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxHeight < 420;
                      final pad = compact
                          ? AppDesignTokens.spaceSm
                          : AppDesignTokens.spaceLg;

                      return Padding(
                        padding: EdgeInsets.all(pad),
                        child: Row(
                          children: [
                            // Left: Featured vehicle showcase with subtle parallax & idle motion
                            Expanded(
                              flex: 6,
                              child: _StaggeredEntrance(
                                animation: _entranceController,
                                start: 0.0,
                                end: 0.65,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                      AppDesignTokens.radiusMd,
                                    ),
                                    border: Border.all(
                                      color: AppUiPalette.borderSubtle,
                                    ),
                                    gradient: AppDesignTokens.showcaseGradient,
                                    boxShadow: AppDesignTokens.panelShadow,
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            AppDesignTokens.radiusMd - 1,
                                          ),
                                          child: AnimatedBuilder(
                                            animation: _ambientController,
                                            builder: (context, child) {
                                              final drift = _reducedMotion
                                                  ? 0.0
                                                  : math.sin(
                                                        _ambientController
                                                                .value *
                                                            2 *
                                                            math.pi,
                                                      ) *
                                                      14.0;
                                              return Transform.translate(
                                                offset: Offset(drift, 0),
                                                child: Transform.scale(
                                                  scale: 1.08,
                                                  child: child,
                                                ),
                                              );
                                            },
                                            child: Opacity(
                                              opacity: 0.24,
                                              child: Image.asset(
                                                'assets/images/environment_v2_1/layers/sky_backdrop.png',
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    const SizedBox.shrink(),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.all(
                                          compact ? 10 : 14,
                                        ),
                                        child: ValueListenableBuilder<String>(
                                          valueListenable: widget
                                              .game
                                              .garageController
                                              .selectedVehicleIdNotifier,
                                          builder: (context, selectedId, _) {
                                            final def =
                                                VehicleRegistry.findById(
                                                  selectedId,
                                                ) ??
                                                VehicleRegistry
                                                    .activeCampaignVehicles
                                                    .first;
                                            final showcaseType =
                                                def.isCampaignEnabled
                                                ? def.type
                                                : VehicleRegistry
                                                      .activeCampaignVehicles
                                                      .first
                                                      .type;
                                            return Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                GameSectionHeading(
                                                  label:
                                                      'GARAGE SHOWCASE • ${def.displayName.toUpperCase()}',
                                                ),
                                                Expanded(
                                                  child: Center(
                                                    child: AnimatedBuilder(
                                                      animation:
                                                          _ambientController,
                                                      builder:
                                                          (context, child) {
                                                        final bob =
                                                            _reducedMotion
                                                            ? 0.0
                                                            : math.sin(
                                                                  _ambientController
                                                                          .value *
                                                                      10 *
                                                                      math.pi,
                                                                ) *
                                                                2.5;
                                                        return Transform
                                                            .translate(
                                                          offset: Offset(
                                                            0,
                                                            bob,
                                                          ),
                                                          child: child,
                                                        );
                                                      },
                                                      child:
                                                          VehicleShowcaseArtwork(
                                                        vehicleType:
                                                            showcaseType,
                                                        height: compact
                                                            ? 112
                                                            : 205,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                if (!compact) ...[
                                                  Text(
                                                    def.description,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppDesignTokens
                                                        .cardSubtitle,
                                                  ),
                                                  const SizedBox(height: 8),
                                                ],
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child:
                                                          AnimatedIndustrialProgress(
                                                        value: campaignProgress,
                                                        height: 5,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      '${ui.completedCount}/${ui.totalMissions}',
                                                      style: const TextStyle(
                                                        color: AppUiPalette
                                                            .textSecondary,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontFamily: 'monospace',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: pad),
                            // Right: Staggered Primary Navigation Actions
                            Expanded(
                              flex: 4,
                              child: Center(
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _StaggeredEntrance(
                                        animation: _entranceController,
                                        start: 0.08,
                                        end: 0.58,
                                        child: GameActionButton(
                                          key: const ValueKey(
                                            'home_btn_play_campaign',
                                          ),
                                          title: 'PLAY CAMPAIGN',
                                          subtitle:
                                              'MISSIONS • All ${ui.totalMissions} levels unlocked',
                                          icon: Icons.play_arrow_rounded,
                                          isPrimary: true,
                                          compact: compact,
                                          onTap: widget.onOpenCampaign,
                                        ),
                                      ),
                                      if (hasResumable) ...[
                                        SizedBox(height: compact ? 7 : 10),
                                        _StaggeredEntrance(
                                          animation: _entranceController,
                                          start: 0.20,
                                          end: 0.72,
                                          child: GameActionButton(
                                            key: const ValueKey(
                                              'home_btn_resume',
                                            ),
                                            title: 'RESUME GAME',
                                            subtitle:
                                                activeMission?.shortTitle ??
                                                'Continue active site shift',
                                            icon: Icons.fast_forward_rounded,
                                            compact: compact,
                                            onTap: widget.onResumeGame,
                                          ),
                                        ),
                                      ],
                                      SizedBox(height: compact ? 7 : 10),
                                      _StaggeredEntrance(
                                        animation: _entranceController,
                                        start: 0.30,
                                        end: 0.84,
                                        child: GameActionButton(
                                          key: const ValueKey('home_btn_garage'),
                                          title: 'VEHICLE GARAGE',
                                          subtitle:
                                              'Inspect 5 active heavy machines',
                                          icon: Icons.garage_rounded,
                                          compact: compact,
                                          onTap: widget.onOpenGarage,
                                        ),
                                      ),
                                      SizedBox(height: compact ? 7 : 10),
                                      _StaggeredEntrance(
                                        animation: _entranceController,
                                        start: 0.42,
                                        end: 1.0,
                                        child: GameActionButton(
                                          key: const ValueKey(
                                            'home_btn_settings_card',
                                          ),
                                          title: 'SETTINGS',
                                          subtitle:
                                              'Audio, camera & HUD options',
                                          icon: Icons.tune_rounded,
                                          compact: compact,
                                          onTap: widget.onOpenSettings,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StaggeredEntrance extends StatelessWidget {
  const _StaggeredEntrance({
    required this.animation,
    required this.start,
    required this.end,
    required this.child,
  });

  final Animation<double> animation;
  final double start;
  final double end;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
