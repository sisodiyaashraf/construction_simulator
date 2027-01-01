import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../home/app_theme.dart';
import '../home/industrial_theme.dart';

/// Stage 20.3 industrial Vehicle Garage screen backed by [VehicleRegistry] and
/// [GarageStateController].
///
/// Displays the 5 active campaign vehicles with a pinned DEPLOY MISSION bar
/// that remains visible without scrolling at 360 dp height, while keeping
/// paused vehicles (`Backhoe Loader`, `Cement Mixer`) non-selectable.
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
    final activeDefs = VehicleRegistry.catalog
        .where((d) => d.isCampaignEnabled)
        .toList(growable: false);
    final pausedDefs = VehicleRegistry.catalog
        .where((d) => !d.isCampaignEnabled)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: IndustrialPalette.bgPrimary,
      body: SafeArea(
        child: ValueListenableBuilder<CampaignUiState>(
          valueListenable: widget.game.campaignUiNotifier,
          builder: (context, campaignUi, _) {
            final activeMission = campaignUi.config.registry.findById(
              campaignUi.selectedMissionId,
            );
            final activeMissionVehicle = activeMission == null
                ? 'EXCAVATOR'
                : VehicleRegistry.definitionForType(
                    activeMission.resolvedAssignedVehicle,
                  ).displayName.toUpperCase();

            return FadeTransition(
              opacity: CurvedAnimation(
                parent: _entranceController,
                curve: Curves.easeOutCubic,
              ),
              child: Column(
                children: [
                  IndustrialHeaderBar(
                    title: 'VEHICLE GARAGE',
                    subtitle: 'ACTIVE MISSION UNIT: $activeMissionVehicle',
                    onBack: widget.onBack,
                    walletBalance: campaignUi.walletBalance,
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
                        final compatibleMissions = campaignUi
                            .config
                            .registry
                            .missions
                            .where(
                              (m) =>
                                  m.resolvedAssignedVehicle == displayDef.type,
                            )
                            .toList(growable: false);
                        final launchMission = compatibleMissions.isNotEmpty
                            ? compatibleMissions.first
                            : activeMission;

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final isCompact =
                                constraints.maxHeight < 400 ||
                                constraints.maxWidth < 850;
                            final railW = isCompact ? 196.0 : 250.0;

                            return Row(
                              children: [
                                // Left fleet rail
                                Container(
                                  width: railW,
                                  decoration: const BoxDecoration(
                                    color: IndustrialPalette.surfaceSecondary,
                                    border: Border(
                                      right: BorderSide(
                                        color: IndustrialPalette.hairlineBorder,
                                      ),
                                    ),
                                  ),
                                  child: ListView(
                                    padding: const EdgeInsets.all(8),
                                    children: [
                                      const IndustrialSectionLabel(
                                        title: 'ACTIVE FLEET (5)',
                                      ),
                                      for (final def in activeDefs)
                                        _FleetTile(
                                          key: ValueKey(
                                            'garage_card_${def.vehicleId}',
                                          ),
                                          name: def.displayName,
                                          category: def.category,
                                          selected:
                                              def.vehicleId ==
                                              displayDef.vehicleId,
                                          onTap: () => widget
                                              .game
                                              .garageController
                                              .selectGarageVehicle(
                                                def.vehicleId,
                                              ),
                                        ),
                                      const SizedBox(height: 6),
                                      const IndustrialSectionLabel(
                                        title: 'PAUSED (2)',
                                      ),
                                      for (final paused in pausedDefs)
                                        _FleetTile(
                                          key: ValueKey(
                                            'garage_paused_${paused.vehicleId}',
                                          ),
                                          name: paused.displayName,
                                          category: 'MAINTENANCE HOLD',
                                          selected: false,
                                          disabled: true,
                                          onTap: null,
                                        ),
                                    ],
                                  ),
                                ),
                                // Right showcase + pinned bottom bar
                                Expanded(
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          10,
                                          14,
                                          4,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    displayDef.displayName
                                                        .toUpperCase(),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: IndustrialPalette
                                                          .textPrimary,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: 0.9,
                                                    ),
                                                  ),
                                                  Text(
                                                    displayDef.description,
                                                    maxLines: isCompact ? 1 : 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: IndustrialPalette
                                                          .textSecondary,
                                                      fontSize: 10.5,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            IndustrialTelemetryChip(
                                              label: 'ROLE',
                                              value: displayDef.category
                                                  .toUpperCase(),
                                              accent: IndustrialPalette
                                                  .constructionOrange,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 6,
                                          ),
                                          child: Center(
                                            child: VehicleShowcaseArtwork(
                                              key: ValueKey(
                                                displayDef.vehicleId,
                                              ),
                                              vehicleType: displayDef.type,
                                              height: isCompact ? 150.0 : 220.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Pinned bottom bar (always visible at 360 dp)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: IndustrialPalette
                                              .surfaceSecondary,
                                          border: Border(
                                            top: BorderSide(
                                              color: IndustrialPalette
                                                  .hairlineBorder,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  IndustrialTelemetryChip(
                                                    label: 'OWNED',
                                                    value: record.owned
                                                        ? 'YES'
                                                        : 'NO',
                                                    accent: record.owned
                                                        ? IndustrialPalette
                                                              .statusSuccess
                                                        : IndustrialPalette
                                                              .textSecondary,
                                                  ),
                                                  IndustrialTelemetryChip(
                                                    label: 'ENG',
                                                    value:
                                                        '${record.engineLevel}/5',
                                                  ),
                                                  IndustrialTelemetryChip(
                                                    label: 'HYD',
                                                    value:
                                                        '${record.hydraulicsLevel}/5',
                                                  ),
                                                  IndustrialTelemetryChip(
                                                    label: 'CAP',
                                                    value:
                                                        '${record.capacityLevel}/5',
                                                  ),
                                                  IndustrialTelemetryChip(
                                                    label: 'JOBS',
                                                    value:
                                                        '${compatibleMissions.length}',
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (widget.onPlayMission != null &&
                                                launchMission != null) ...[
                                              const SizedBox(width: 10),
                                              FilledButton.icon(
                                                key: const ValueKey(
                                                  'garage_btn_play',
                                                ),
                                                onPressed: () =>
                                                    widget.onPlayMission!(
                                                      launchMission.missionId,
                                                    ),
                                                style: FilledButton.styleFrom(
                                                  backgroundColor:
                                                      IndustrialPalette
                                                          .constructionOrange,
                                                  foregroundColor: Colors.black,
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 10,
                                                      ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          IndustrialTokens
                                                              .radiusSm,
                                                        ),
                                                  ),
                                                ),
                                                icon: const Icon(
                                                  Icons.play_arrow_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'PLAY',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 0.8,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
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

class _FleetTile extends StatelessWidget {
  const _FleetTile({
    required this.name,
    required this.category,
    required this.selected,
    required this.onTap,
    this.disabled = false,
    super.key,
  });

  final String name;
  final String category;
  final bool selected;
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(IndustrialTokens.radiusSm),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: IndustrialTokens.panelDecoration(
              color: selected
                  ? IndustrialPalette.constructionOrangeMuted
                  : IndustrialPalette.bgPrimary,
              borderColor: selected
                  ? IndustrialPalette.constructionOrange
                  : IndustrialPalette.hairlineBorder,
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 22,
                  color: selected
                      ? IndustrialPalette.constructionOrange
                      : (disabled
                            ? IndustrialPalette.hairlineBorder
                            : IndustrialPalette.steelHighlight),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: disabled
                              ? IndustrialPalette.textSecondary.withAlpha(120)
                              : (selected
                                    ? IndustrialPalette.constructionOrange
                                    : IndustrialPalette.textPrimary),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: IndustrialPalette.textSecondary.withAlpha(
                            disabled ? 110 : 220,
                          ),
                          fontSize: 8.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle,
                    size: 14,
                    color: IndustrialPalette.constructionOrange,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
