import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_type.dart';

/// Shared industrial dark-graphite & construction-yellow palette for Stage 18.2 UI.
class AppUiPalette {
  AppUiPalette._();

  static const Color bgDark = Color(0xFF0E131A);
  static const Color surfaceGraphite = Color(0xFF171E27);
  static const Color surfaceElevated = Color(0xFF202A36);
  static const Color borderSubtle = Color(0xFF2E3B4B);
  static const Color accentYellow = Color(0xFFFFB300);
  static const Color accentYellowMuted = Color(0x33FFB300);
  static const Color textPrimary = Color(0xFFF3F6FA);
  static const Color textSecondary = Color(0xFFA6B4C4);
  static const Color statusSuccess = Color(0xFF4CAF50);
  static const Color statusDanger = Color(0xFFE53935);
}

/// Approved showcase artwork paths for the 5 active campaign vehicles.
class VehicleShowcaseArtwork extends StatelessWidget {
  const VehicleShowcaseArtwork({
    required this.vehicleType,
    this.height = 160.0,
    this.fit = BoxFit.contain,
    super.key,
  });

  final VehicleType vehicleType;
  final double height;
  final BoxFit fit;

  static String? assetPathFor(VehicleType type) {
    switch (type) {
      case VehicleType.excavator:
        return 'assets/images/excavator/excavator_custom_manual_name.png';
      case VehicleType.dumpTruck:
        return 'assets/images/vehicles/dump_truck/body/dump_truck_dump_bed.png';
      case VehicleType.telehandler:
        return 'assets/images/vehicles/telehandler/body/telehandler_main_chassis.png';
      case VehicleType.heavyHaul:
        return 'assets/images/vehicles/heavy_haul_lowboy/master/heavy_haul_lowboy_master_reference.png';
      case VehicleType.mobileCrane:
        return 'assets/images/vehicles/mobile_crane_v6_1_1/components/v6_1_1_boom_base.png';
      case VehicleType.backhoeLoader:
      case VehicleType.cementMixer:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = assetPathFor(vehicleType);
    if (path == null) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Icon(
            Icons.block,
            color: AppUiPalette.textSecondary,
            size: 40,
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: Image.asset(
        path,
        fit: fit,
        errorBuilder: (_, _, _) => const Center(
          child: Icon(
            Icons.precision_manufacturing,
            color: AppUiPalette.accentYellow,
            size: 48,
          ),
        ),
      ),
    );
  }
}

/// Reusable industrial header bar for Home, Garage, Campaign, and Settings screens.
class AppScreenHeader extends StatelessWidget {
  const AppScreenHeader({
    required this.title,
    required this.subtitle,
    required this.walletBalance,
    this.onBack,
    this.trailing,
    super.key,
  });

  final String title;
  final String subtitle;
  final int walletBalance;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppUiPalette.surfaceGraphite,
        border: Border(
          bottom: BorderSide(color: AppUiPalette.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          if (onBack != null) ...[
            IconButton(
              key: const ValueKey('screen_btn_back'),
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back, color: AppUiPalette.textPrimary),
              style: IconButton.styleFrom(
                backgroundColor: AppUiPalette.surfaceElevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: const BorderSide(color: AppUiPalette.borderSubtle),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppUiPalette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppUiPalette.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppUiPalette.accentYellowMuted,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppUiPalette.accentYellow, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monetization_on,
                  color: AppUiPalette.accentYellow,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  '$walletBalance COINS',
                  style: const TextStyle(
                    color: AppUiPalette.accentYellow,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}
