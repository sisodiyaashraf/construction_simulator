import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../../game/missions/mission_state.dart';
import 'app_theme.dart';

/// Production Home Screen for Construction Simulator.
class HomeScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: ValueListenableBuilder<CampaignUiState>(
          valueListenable: game.campaignUiNotifier,
          builder: (context, ui, _) {
            final attempt = ui.progress.activeAttemptProgress;
            final hasResumable =
                attempt.missionStarted &&
                attempt.state != MissionState.completed;
            final activeMission = ui.config.registry.findById(
              ui.selectedMissionId,
            );

            return Column(
              children: [
                AppScreenHeader(
                  title: 'CONSTRUCTION SIMULATOR',
                  subtitle:
                      'OPERATOR PROFILE • ${ui.completedCount}/${ui.totalMissions} MISSIONS COMPLETED',
                  walletBalance: ui.walletBalance,
                  trailing: IconButton(
                    key: const ValueKey('home_btn_settings'),
                    onPressed: onOpenSettings,
                    tooltip: 'Settings',
                    icon: const Icon(
                      Icons.settings,
                      color: AppUiPalette.textPrimary,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: AppUiPalette.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(color: AppUiPalette.borderSubtle),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxHeight < 420;
                      return Padding(
                        padding: EdgeInsets.all(compact ? 10 : 18),
                        child: Row(
                          children: [
                            // Left: Vehicle showcase on construction backdrop
                            Expanded(
                              flex: 6,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppUiPalette.borderSubtle,
                                  ),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF1F2D3D),
                                      Color(0xFF131A22),
                                    ],
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: Opacity(
                                        opacity: 0.22,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(11),
                                          child: Image.asset(
                                            'assets/images/environment_v2_1/layers/sky_backdrop.png',
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const SizedBox.shrink(),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: ValueListenableBuilder<String>(
                                        valueListenable: game.garageController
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
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: AppUiPalette
                                                      .accentYellowMuted,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  'GARAGE SHOWCASE • ${def.displayName.toUpperCase()}',
                                                  style: const TextStyle(
                                                    color: AppUiPalette
                                                        .accentYellow,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.8,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Center(
                                                  child: VehicleShowcaseArtwork(
                                                    vehicleType: showcaseType,
                                                    height: compact ? 130 : 210,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                def.description,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: AppUiPalette
                                                      .textSecondary,
                                                  fontSize: 11,
                                                ),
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
                            SizedBox(width: compact ? 10 : 18),
                            // Right: Primary Navigation Actions
                            Expanded(
                              flex: 4,
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _HomeActionCard(
                                      key: const ValueKey(
                                        'home_btn_play_campaign',
                                      ),
                                      title: 'PLAY CAMPAIGN',
                                      subtitle:
                                          'All ${ui.totalMissions} levels unlocked • Select any job',
                                      icon: Icons.play_arrow_rounded,
                                      isPrimary: true,
                                      onTap: onOpenCampaign,
                                    ),
                                    if (hasResumable) ...[
                                      const SizedBox(height: 10),
                                      _HomeActionCard(
                                        key: const ValueKey('home_btn_resume'),
                                        title: 'RESUME GAME',
                                        subtitle:
                                            activeMission?.shortTitle ??
                                            'Continue active site shift',
                                        icon: Icons.fast_forward_rounded,
                                        onTap: onResumeGame,
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    _HomeActionCard(
                                      key: const ValueKey('home_btn_garage'),
                                      title: 'VEHICLE GARAGE',
                                      subtitle:
                                          'Inspect 5 active heavy machines',
                                      icon: Icons.garage_rounded,
                                      onTap: onOpenGarage,
                                    ),
                                    const SizedBox(height: 10),
                                    _HomeActionCard(
                                      key: const ValueKey(
                                        'home_btn_settings_card',
                                      ),
                                      title: 'SETTINGS',
                                      subtitle: 'Audio, camera & HUD options',
                                      icon: Icons.tune_rounded,
                                      onTap: onOpenSettings,
                                    ),
                                  ],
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

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.isPrimary = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final bg = isPrimary
        ? AppUiPalette.accentYellow
        : AppUiPalette.surfaceGraphite;
    final fg = isPrimary ? const Color(0xFF11151B) : AppUiPalette.textPrimary;
    final sub = isPrimary
        ? const Color(0xFF28303B)
        : AppUiPalette.textSecondary;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isPrimary
                  ? AppUiPalette.accentYellow
                  : AppUiPalette.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: fg, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: sub, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: fg, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
