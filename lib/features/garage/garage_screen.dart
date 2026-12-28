import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../home/app_theme.dart';

/// Dedicated Vehicle Garage screen backed by [VehicleRegistry] and [GarageStateController].
///
/// Displays the 5 active campaign vehicles for inspection and showcase selection,
/// while keeping paused vehicles (`Backhoe Loader`, `Cement Mixer`) disabled.
/// Garage selection never overrides the active campaign mission's assigned vehicle.
class GarageScreen extends StatelessWidget {
  const GarageScreen({
    required this.game,
    required this.onBack,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final activeDefs = VehicleRegistry.activeCampaignVehicles;
    final pausedDefs = VehicleRegistry.allDefinitions
        .where((d) => !d.isCampaignEnabled)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: game.campaignUiNotifier,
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
                  onBack: onBack,
                ),
                Expanded(
                  child: ValueListenableBuilder<String>(
                    valueListenable:
                        game.garageController.selectedVehicleIdNotifier,
                    builder: (context, selectedId, _) {
                      final selectedDef =
                          VehicleRegistry.findById(selectedId) ??
                          activeDefs.first;
                      final displayDef = selectedDef.isCampaignEnabled
                          ? selectedDef
                          : activeDefs.first;
                      final record = game.garageController.recordFor(
                        displayDef.vehicleId,
                      );

                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            // Left: Vehicle Selector List (5 active + paused notice)
                            Expanded(
                              flex: 4,
                              child: ListView(
                                children: [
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
                                        onTap: () {
                                          game.garageController
                                              .selectGarageVehicle(
                                                def.vehicleId,
                                              );
                                          game.campaignManager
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
                                      borderRadius: BorderRadius.circular(8),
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
                            // Right: Selected Vehicle Showcase
                            Expanded(
                              flex: 6,
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppUiPalette.surfaceGraphite,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppUiPalette.borderSubtle,
                                  ),
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: SingleChildScrollView(
                                    key: ValueKey(displayDef.vehicleId),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                displayDef.displayName
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  color:
                                                      AppUiPalette.textPrimary,
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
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
                                                displayDef.category
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  color:
                                                      AppUiPalette.accentYellow,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Center(
                                          child: VehicleShowcaseArtwork(
                                            vehicleType: displayDef.type,
                                            height:
                                                (MediaQuery.sizeOf(context)
                                                            .height *
                                                        0.21)
                                                    .clamp(92.0, 150.0),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          displayDef.description,
                                          style: const TextStyle(
                                            color: AppUiPalette.textSecondary,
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
                                              value: '${record.engineLevel}/5',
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
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        const Text(
                                          'Garage selection is for showcase inspection only and does not override any campaign mission vehicle.',
                                          style: TextStyle(
                                            color: AppUiPalette.textSecondary,
                                            fontSize: 10,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ],
                                    ),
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

class _GarageVehicleTile extends StatelessWidget {
  const _GarageVehicleTile({
    required this.definition,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final VehicleDefinition definition;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppUiPalette.surfaceElevated
          : AppUiPalette.surfaceGraphite,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? AppUiPalette.accentYellow
                  : AppUiPalette.borderSubtle,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      definition.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isSelected
                            ? AppUiPalette.accentYellow
                            : AppUiPalette.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      definition.category,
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
              if (isSelected)
                const Icon(
                  Icons.check_circle,
                  color: AppUiPalette.accentYellow,
                  size: 18,
                ),
            ],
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
