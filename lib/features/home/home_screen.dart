import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../../game/missions/mission_state.dart';
import 'app_theme.dart';
import 'industrial_theme.dart';

/// Stage 20.3 industrial Home Screen for Construction Simulator.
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

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reducedMotion) {
      _entranceController.value = 1.0;
    } else {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: IndustrialPalette.bgPrimary,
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
            final completedCount = ui.progress.completedCount;
            final totalCount = ui.totalMissions;

            return FadeTransition(
              opacity: CurvedAnimation(
                parent: _entranceController,
                curve: Curves.easeOutCubic,
              ),
              child: Column(
                children: [
                  IndustrialHeaderBar(
                    title: 'CONSTRUCTION SIMULATOR',
                    subtitle:
                        'HEAVY MACHINERY OPERATIONS • $completedCount/$totalCount MISSIONS',
                    walletBalance: ui.walletBalance,
                    trailing: InkWell(
                      key: const ValueKey('home_btn_settings'),
                      onTap: widget.onOpenSettings,
                      borderRadius: BorderRadius.circular(
                        IndustrialTokens.radiusSm,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: IndustrialTokens.panelDecoration(
                          color: IndustrialPalette.bgPrimary,
                        ),
                        child: const Icon(
                          Icons.settings_outlined,
                          color: IndustrialPalette.textPrimary,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact =
                            constraints.maxHeight < 380 ||
                            constraints.maxWidth < 850;
                        final railWidth = isCompact ? 248.0 : 290.0;

                        return Stack(
                          children: [
                            // Full-bleed industrial hangar backdrop
                            const Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment(0.3, 0.0),
                                    radius: 1.1,
                                    colors: [
                                      Color(0xFF1A222D),
                                      IndustrialPalette.bgPrimary,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            // Center-right large vehicle stage
                            Positioned(
                              left: railWidth + 24,
                              right: 20,
                              top: 14,
                              bottom: 14,
                              child: ValueListenableBuilder<String>(
                                valueListenable: widget
                                    .game
                                    .garageController
                                    .selectedVehicleIdNotifier,
                                builder: (context, selectedId, _) {
                                  final vehicleDef =
                                      VehicleRegistry.findById(selectedId) ??
                                      VehicleRegistry.definitionForType(
                                        VehicleRegistry.typeForId(selectedId) ??
                                            widget
                                                .game
                                                .garageController
                                                .selectedVehicleType,
                                      );
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          IndustrialTelemetryChip(
                                            label: 'FLEET UNIT',
                                            value: vehicleDef.displayName
                                                .toUpperCase(),
                                            accent: IndustrialPalette
                                                .constructionOrange,
                                          ),
                                          IndustrialTelemetryChip(
                                            label: 'CAMPAIGN',
                                            value:
                                                '$completedCount / $totalCount',
                                          ),
                                        ],
                                      ),
                                      Expanded(
                                        child: Center(
                                          child: VehicleShowcaseArtwork(
                                            vehicleType: vehicleDef.type,
                                            height: isCompact ? 175.0 : 260.0,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            // Left industrial action rail (no stacked card clutter)
                            Positioned(
                              left: 16,
                              bottom: 14,
                              top: 14,
                              width: railWidth,
                              child: Align(
                                alignment: Alignment.bottomLeft,
                                child: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      IndustrialActionButton(
                                        key: const ValueKey(
                                          'home_btn_play_campaign',
                                        ),
                                        label: 'PLAY CAMPAIGN',
                                        subtitle:
                                            '$totalCount MISSIONS UNLOCKED',
                                        icon: Icons.play_arrow_rounded,
                                        primary: true,
                                        onTap: widget.onOpenCampaign,
                                      ),
                                      if (hasResumable) ...[
                                        const SizedBox(height: 8),
                                        IndustrialActionButton(
                                          key: const ValueKey('home_btn_resume'),
                                          label: 'RESUME MISSION',
                                          subtitle:
                                              activeMission?.shortTitle ??
                                              'ACTIVE SITE',
                                          icon: Icons.fast_forward_rounded,
                                          onTap: widget.onResumeGame,
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      IndustrialActionButton(
                                        key: const ValueKey('home_btn_garage'),
                                        label: 'VEHICLE GARAGE',
                                        subtitle: '5 ACTIVE HEAVY MACHINES',
                                        icon: Icons.precision_manufacturing,
                                        onTap: widget.onOpenGarage,
                                      ),
                                      const SizedBox(height: 8),
                                      IndustrialActionButton(
                                        key: const ValueKey(
                                          'home_btn_settings_card',
                                        ),
                                        label: 'SETTINGS',
                                        subtitle:
                                            'AUDIO • CAMERA • SENSITIVITY',
                                        icon: Icons.tune,
                                        onTap: widget.onOpenSettings,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
