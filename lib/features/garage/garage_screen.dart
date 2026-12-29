import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../home/app_theme.dart';
import '../home/ui_components.dart';

/// Stage 19.1 modern Vehicle Garage screen backed by [VehicleRegistry] and
/// [GarageStateController].
///
/// Displays the 5 active campaign vehicles for animated showcase selection,
/// while keeping paused vehicles (`Backhoe Loader`, `Cement Mixer`) unavailable.
class GarageScreen extends StatefulWidget {
  const GarageScreen({
    required this.game,
    required this.onBack,
    this.onPlayMission,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback onBack;
  final void Function(String missionId)? onPlayMission;

  @override
  State<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends State<GarageScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: AppDesignTokens.entranceDuration,
  );

  late final AnimationController _idleController = AnimationController(
    vsync: this,
    duration: AppDesignTokens.vehicleIdleDuration,
  );

  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _entranceController.forward();
    _idleController.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnims = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnims != _reducedMotion) {
      _reducedMotion = disableAnims;
      if (_reducedMotion) {
        _entranceController.value = 1.0;
        _idleController.stop();
      } else if (!_idleController.isAnimating) {
        _idleController.repeat();
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _idleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeDefs = VehicleRegistry.activeCampaignVehicles;
    final pausedDefs = VehicleRegistry.allDefinitions
        .where((d) => !d.isCampaignEnabled)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: ValueListenableBuilder<CampaignUiState>(
          valueListenable: widget.game.campaignUiNotifier,
          builder: (context, ui, _) {
            final activeMission = ui.config.registry.findById(
              ui.selectedMissionId,
            );
            final missionVehicleName = activeMission == null
                ? 'None'
                : VehicleRegistry.definitionForType(
                    activeMission.resolvedAssignedVehicle,
                  ).displayName;

            return Column(
              children: [
                AppScreenHeader(
                  title: 'VEHICLE GARAGE',
                  subtitle:
                      'SHOWCASE SELECTION • ACTIVE MISSION VEHICLE: ${missionVehicleName.toUpperCase()}',
                  walletBalance: ui.walletBalance,
                  onBack: widget.onBack,
                ),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable:
                        widget.game.garageController.selectedVehicleIdNotifier,
                    builder: (context, selectedId, _) {
                      final selectedDef =
                          VehicleRegistry.findById(selectedId) ??
                          activeDefs.first;
                      final displayDef = selectedDef.isCampaignEnabled
                          ? selectedDef
                          : activeDefs.first;
                      final record = widget.game.garageController.recordFor(
                        displayDef.vehicleId,
                      );
                      final compatibleMissions = ui.config.missions
                          .where(
                            (m) =>
                                m.resolvedAssignedVehicle == displayDef.type,
                          )
                          .toList(growable: false);
                      final launchMission = compatibleMissions.isNotEmpty
                          ? compatibleMissions.first
                          : activeMission;
                      final showcaseHeight =
                          (MediaQuery.sizeOf(context).height * 0.21)
                              .clamp(92.0, 150.0);

                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            // Left: Animated 5-vehicle selector list + paused notice
                            Expanded(
                              flex: 4,
                              child: ListView(
                                children: [
                                  const GameSectionHeading(
                                    label: 'ACTIVE FLEET • 5 MACHINES',
                                  ),
                                  const SizedBox(height: 8),
                                  for (final def in activeDefs)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: _GarageVehicleTile(
                                        key: ValueKey(
                                          'garage_card_${def.vehicleId}',
                                        ),
                                        definition: def,
                                        isSelected:
                                            def.vehicleId ==
                                            displayDef.vehicleId,
                                        reducedMotion: _reducedMotion,
                                        onTap: () {
                                          widget.game.garageController
                                              .selectGarageVehicle(
                                                def.vehicleId,
                                              );
                                          widget.game.campaignManager
                                              .queueCampaignCheckpoint(
                                                force: true,
                                              );
                                        },
                                      ),
                                    ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppUiPalette.surfaceGraphite,
                                      borderRadius: BorderRadius.circular(
                                        AppDesignTokens.radiusSm,
                                      ),
                                      border: Border.all(
                                        color: AppUiPalette.borderSubtle,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'WORKSHOP PAUSED (UNAVAILABLE)',
                                          style: TextStyle(
                                            color: AppUiPalette.textSecondary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.6,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        for (final paused in pausedDefs)
                                          Text(
                                            '• ${paused.displayName} — Paused',
                                            key: ValueKey(
                                              'garage_paused_${paused.vehicleId}',
                                            ),
                                            style: const TextStyle(
                                              color: AppUiPalette.textSecondary,
                                              fontSize: 11,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            // Right: Central Vehicle Showcase & Animated Info Panel
                            Expanded(
                              flex: 6,
                              child: FadeTransition(
                                opacity: CurvedAnimation(
                                  parent: _entranceController,
                                  curve: Curves.easeOutCubic,
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: AppDesignTokens.showcaseGradient,
                                    borderRadius: BorderRadius.circular(
                                      AppDesignTokens.radiusMd,
                                    ),
                                    border: Border.all(
                                      color: AppUiPalette.borderSubtle,
                                    ),
                                    boxShadow: AppDesignTokens.panelShadow,
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            AppDesignTokens.radiusMd - 1,
                                          ),
                                          child: Opacity(
                                            opacity: 0.18,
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
                                        child: AnimatedSwitcher(
                                          duration: _reducedMotion
                                              ? Duration.zero
                                              : AppDesignTokens
                                                  .transitionDuration,
                                          transitionBuilder:
                                              (child, animation) {
                                            if (_reducedMotion) return child;
                                            return FadeTransition(
                                              opacity: animation,
                                              child: SlideTransition(
                                                position: Tween<Offset>(
                                                  begin: const Offset(
                                                    0.03,
                                                    0.0,
                                                  ),
                                                  end: Offset.zero,
                                                ).animate(animation),
                                                child: child,
                                              ),
                                            );
                                          },
                                          child: SingleChildScrollView(
                                            key: ValueKey(displayDef.vehicleId),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        displayDef.displayName
                                                            .toUpperCase(),
                                                        style: const TextStyle(
                                                          color: AppUiPalette
                                                              .textPrimary,
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                            horizontal: 8,
                                                            vertical: 4,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: AppUiPalette
                                                            .accentYellowMuted,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                      ),
                                                      child: Text(
                                                        displayDef.category
                                                            .toUpperCase(),
                                                        style: const TextStyle(
                                                          color: AppUiPalette
                                                              .accentYellow,
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Center(
                                                  child: AnimatedBuilder(
                                                    animation: _idleController,
                                                    builder: (context, child) {
                                                      final bob = _reducedMotion
                                                          ? 0.0
                                                          : math.sin(
                                                                _idleController
                                                                        .value *
                                                                    2 *
                                                                    math.pi,
                                                              ) *
                                                              2.5;
                                                      return Transform
                                                          .translate(
                                                        offset: Offset(0, bob),
                                                        child: child,
                                                      );
                                                    },
                                                    child:
                                                        VehicleShowcaseArtwork(
                                                      vehicleType:
                                                          displayDef.type,
                                                      height: showcaseHeight,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 10),
                                                Text(
                                                  displayDef.description,
                                                  style: const TextStyle(
                                                    color: AppUiPalette
                                                        .textSecondary,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  children: [
                                                    _GarageStatusChip(
                                                      label: 'OWNED',
                                                      value: record.owned
                                                          ? 'YES'
                                                          : 'NO',
                                                    ),
                                                    _GarageStatusChip(
                                                      label: 'ENGINE LVL',
                                                      value:
                                                          '${record.engineLevel}/5',
                                                    ),
                                                    _GarageStatusChip(
                                                      label: 'HYDRAULICS LVL',
                                                      value:
                                                          '${record.hydraulicsLevel}/5',
                                                    ),
                                                    _GarageStatusChip(
                                                      label: 'CAPACITY LVL',
                                                      value:
                                                          '${record.capacityLevel}/5',
                                                    ),
                                                    _GarageStatusChip(
                                                      label: 'CAMPAIGN JOBS',
                                                      value:
                                                          '${compatibleMissions.length}',
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  children: [
                                                    const Expanded(
                                                      child: Text(
                                                        'Garage selection is for showcase inspection only and does not override any campaign mission vehicle.',
                                                        style: TextStyle(
                                                          color: AppUiPalette
                                                              .textSecondary,
                                                          fontSize: 10,
                                                          fontStyle:
                                                              FontStyle.italic,
                                                        ),
                                                      ),
                                                    ),
                                                    if (widget.onPlayMission !=
                                                            null &&
                                                        launchMission !=
                                                            null) ...[
                                                      const SizedBox(width: 12),
                                                      _GaragePlayButton(
                                                        key: const ValueKey(
                                                          'garage_btn_play',
                                                        ),
                                                        reducedMotion:
                                                            _reducedMotion,
                                                        onTap: () => widget
                                                            .onPlayMission!(
                                                          launchMission
                                                              .missionId,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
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

class _GarageVehicleTile extends StatefulWidget {
  const _GarageVehicleTile({
    required this.definition,
    required this.isSelected,
    required this.reducedMotion,
    required this.onTap,
    super.key,
  });

  final VehicleDefinition definition;
  final bool isSelected;
  final bool reducedMotion;
  final VoidCallback onTap;

  @override
  State<_GarageVehicleTile> createState() => _GarageVehicleTileState();
}

class _GarageVehicleTileState extends State<_GarageVehicleTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final animDuration = widget.reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return AnimatedScale(
      scale: (_pressed && !widget.reducedMotion) ? 0.97 : 1.0,
      duration: widget.reducedMotion
          ? Duration.zero
          : AppDesignTokens.pressDuration,
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusSm),
        child: InkWell(
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusSm),
          child: AnimatedContainer(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              gradient: widget.isSelected
                  ? const LinearGradient(
                      colors: [Color(0xFF263342), Color(0xFF1A232E)],
                    )
                  : AppDesignTokens.surfaceGradient,
              borderRadius: BorderRadius.circular(AppDesignTokens.radiusSm),
              border: Border.all(
                color: widget.isSelected
                    ? AppUiPalette.accentYellow
                    : AppUiPalette.borderSubtle,
                width: widget.isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: animDuration,
                  width: widget.isSelected ? 4 : 0,
                  height: 26,
                  margin: EdgeInsets.only(right: widget.isSelected ? 10 : 0),
                  decoration: BoxDecoration(
                    color: AppUiPalette.accentYellow,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.definition.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.isSelected
                              ? AppUiPalette.accentYellow
                              : AppUiPalette.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        widget.definition.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppUiPalette.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedScale(
                  scale: widget.isSelected ? 1.0 : 0.0,
                  duration: animDuration,
                  child: const Icon(
                    Icons.check_circle,
                    color: AppUiPalette.accentYellow,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GaragePlayButton extends StatefulWidget {
  const _GaragePlayButton({
    required this.reducedMotion,
    required this.onTap,
    super.key,
  });

  final bool reducedMotion;
  final VoidCallback onTap;

  @override
  State<_GaragePlayButton> createState() => _GaragePlayButtonState();
}

class _GaragePlayButtonState extends State<_GaragePlayButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: (_pressed && !widget.reducedMotion) ? 0.96 : 1.0,
      duration: widget.reducedMotion
          ? Duration.zero
          : AppDesignTokens.pressDuration,
      child: FilledButton.icon(
        onPressed: widget.onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppUiPalette.accentYellow,
          foregroundColor: AppUiPalette.textOnAccent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDesignTokens.radiusSm),
          ),
        ),
        icon: const Icon(Icons.play_arrow_rounded, size: 18),
        label: const Text(
          'PLAY',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

class _GarageStatusChip extends StatelessWidget {
  const _GarageStatusChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppUiPalette.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppUiPalette.borderSubtle),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          color: AppUiPalette.textPrimary,
          fontSize: 11,
          fontFamily: 'monospace',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
