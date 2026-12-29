import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_type.dart';
import 'ui_components.dart';

/// Shared industrial dark-graphite & construction-yellow palette for Stage 18.2+ UI.
class AppUiPalette {
  AppUiPalette._();

  static const Color bgDark = Color(0xFF0E131A);
  static const Color surfaceGraphite = Color(0xFF171E27);
  static const Color surfaceElevated = Color(0xFF202A36);
  static const Color borderSubtle = Color(0xFF2E3B4B);
  static const Color accentYellow = Color(0xFFFFB300);
  static const Color accentYellowDeep = Color(0xFFE08B00);
  static const Color accentYellowMuted = Color(0x33FFB300);
  static const Color textPrimary = Color(0xFFF3F6FA);
  static const Color textSecondary = Color(0xFFA6B4C4);
  static const Color textOnAccent = Color(0xFF11151B);
  static const Color textSubOnAccent = Color(0xFF28303B);
  static const Color statusSuccess = Color(0xFF4CAF50);
  static const Color statusDanger = Color(0xFFE53935);
}

/// Stage 19.0 reusable design tokens (spacing, radii, typography, gradients, motion).
class AppDesignTokens {
  AppDesignTokens._();

  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;

  static const double spaceXs = 6.0;
  static const double spaceSm = 10.0;
  static const double spaceMd = 14.0;
  static const double spaceLg = 18.0;

  static const Duration entranceDuration = Duration(milliseconds: 420);
  static const Duration pressDuration = Duration(milliseconds: 95);
  static const Duration transitionDuration = Duration(milliseconds: 220);
  static const Duration parallaxDuration = Duration(seconds: 18);
  static const Duration vehicleIdleDuration = Duration(milliseconds: 3200);
  static const Duration walletCountDuration = Duration(milliseconds: 450);

  static const LinearGradient surfaceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1D2632),
      Color(0xFF141B23),
    ],
  );

  static const LinearGradient showcaseGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF1F2D3D),
      Color(0xFF121922),
    ],
  );

  static const LinearGradient primaryButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFC107),
      AppUiPalette.accentYellowDeep,
    ],
  );

  static const List<BoxShadow> panelShadow = [
    BoxShadow(
      color: Color(0x44000000),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];

  static const TextStyle displayHeading = TextStyle(
    color: AppUiPalette.textPrimary,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.0,
  );

  static const TextStyle sectionTitle = TextStyle(
    color: AppUiPalette.accentYellow,
    fontSize: 10.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.1,
  );

  static const TextStyle cardTitle = TextStyle(
    color: AppUiPalette.textPrimary,
    fontSize: 14,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.5,
  );

  static const TextStyle cardSubtitle = TextStyle(
    color: AppUiPalette.textSecondary,
    fontSize: 11,
  );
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
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) {
            return child;
          }
          return const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor:
                    AlwaysStoppedAnimation<Color>(AppUiPalette.accentYellow),
              ),
            ),
          );
        },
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
          AnimatedWalletBadge(balance: walletBalance),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}
