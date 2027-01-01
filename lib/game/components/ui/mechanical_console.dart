import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../features/home/industrial_theme.dart';
import '../vehicles/vehicle_type.dart';

/// Chamfered dark-gunmetal console frame with exposed corner bolts.
class ChamferedConsoleFrame extends StatelessWidget {
  const ChamferedConsoleFrame({
    required this.child,
    this.title,
    this.borderColor = IndustrialPalette.hairlineBorder,
    this.accentColor = IndustrialPalette.constructionOrange,
    this.padding = const EdgeInsets.all(6),
    this.chamfer = 8.0,
    super.key,
  });

  final Widget child;
  final String? title;
  final Color borderColor;
  final Color accentColor;
  final EdgeInsetsGeometry padding;
  final double chamfer;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ChamferedFramePainter(
        borderColor: borderColor,
        accentColor: accentColor,
        chamfer: chamfer,
      ),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 4, bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 6, height: 2, color: accentColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        title!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: IndustrialTokens.telemetryLabel.copyWith(
                          fontSize: 7.5,
                          letterSpacing: 0.9,
                          color: IndustrialPalette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class _ChamferedFramePainter extends CustomPainter {
  const _ChamferedFramePainter({
    required this.borderColor,
    required this.accentColor,
    required this.chamfer,
  });

  final Color borderColor;
  final Color accentColor;
  final double chamfer;

  @override
  void paint(Canvas canvas, Size size) {
    final c = math.min(chamfer, math.min(size.width, size.height) * 0.25);
    final path = Path()
      ..moveTo(c, 0)
      ..lineTo(size.width - c, 0)
      ..lineTo(size.width, c)
      ..lineTo(size.width, size.height - c)
      ..lineTo(size.width - c, size.height)
      ..lineTo(c, size.height)
      ..lineTo(0, size.height - c)
      ..lineTo(0, c)
      ..close();

    // Gunmetal body
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xE0131922)
        ..style = PaintingStyle.fill,
    );

    // Outer steel hairline
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke,
    );

    // Exposed corner bolts
    final boltPaint = Paint()..color = const Color(0xFF47576B);
    final boltCenter = Paint()..color = const Color(0xFF1A222C);
    final inset = math.max(5.0, c * 0.75);
    final bolts = <Offset>[
      Offset(inset, inset),
      Offset(size.width - inset, inset),
      Offset(inset, size.height - inset),
      Offset(size.width - inset, size.height - inset),
    ];
    for (final b in bolts) {
      canvas.drawCircle(b, 2.0, boltPaint);
      canvas.drawCircle(b, 0.8, boltCenter);
    }
  }

  @override
  bool shouldRepaint(covariant _ChamferedFramePainter old) =>
      old.borderColor != borderColor ||
      old.accentColor != accentColor ||
      old.chamfer != chamfer;
}

/// Recessed physical-looking hold button with amber/red LED indicator bar.
class MechanicalHoldButton extends StatefulWidget {
  const MechanicalHoldButton({
    required this.icon,
    required this.label,
    required this.onHoldChanged,
    this.width = 50.0,
    this.height = 40.0,
    this.iconSize = 14.0,
    this.fontSize = 8.0,
    this.activeColor = IndustrialPalette.constructionOrange,
    super.key,
  });

  final IconData icon;
  final String label;
  final ValueChanged<bool> onHoldChanged;
  final double width;
  final double height;
  final double iconSize;
  final double fontSize;
  final Color activeColor;

  @override
  State<MechanicalHoldButton> createState() => _MechanicalHoldButtonState();
}

class _MechanicalHoldButtonState extends State<MechanicalHoldButton> {
  bool _pressed = false;
  int? _pointerId;

  void _setPressed(bool next) {
    if (_pressed == next) return;
    if (mounted) {
      setState(() => _pressed = next);
    } else {
      _pressed = next;
    }
    widget.onHoldChanged(next);
  }

  @override
  void dispose() {
    if (_pressed) {
      _pressed = false;
      widget.onHoldChanged(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _pressed;
    return Semantics(
      button: true,
      selected: active,
      label: widget.label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointerId != null) return;
          _pointerId = e.pointer;
          _setPressed(true);
        },
        onPointerUp: (e) {
          if (e.pointer != _pointerId) return;
          _pointerId = null;
          _setPressed(false);
        },
        onPointerCancel: (e) {
          if (e.pointer != _pointerId) return;
          _pointerId = null;
          _setPressed(false);
        },
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: active
                ? widget.activeColor.withAlpha(48)
                : IndustrialPalette.bgPrimary,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: active
                  ? widget.activeColor
                  : IndustrialPalette.hairlineBorder,
              width: active ? 1.4 : 1.0,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Illuminated LED indicator bar
                Container(
                  width: widget.width * 0.42,
                  height: 2.0,
                  margin: const EdgeInsets.only(bottom: 3),
                  color: active
                      ? widget.activeColor
                      : IndustrialPalette.steelHighlight,
                ),
                Icon(
                  widget.icon,
                  size: widget.iconSize,
                  color: active
                      ? widget.activeColor
                      : IndustrialPalette.textPrimary,
                ),
                const SizedBox(height: 1),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active
                        ? widget.activeColor
                        : IndustrialPalette.textSecondary,
                    fontSize: widget.fontSize,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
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

/// Maps active campaign vehicle types to dedicated overhead RGBA map marker assets.
class VehicleMapIconRegistry {
  const VehicleMapIconRegistry._();

  static const Map<VehicleType, String> _assets = <VehicleType, String>{
    VehicleType.excavator:
        'assets/images/ui/map_icons/map_icon_excavator.png',
    VehicleType.dumpTruck:
        'assets/images/ui/map_icons/map_icon_dump_truck.png',
    VehicleType.telehandler:
        'assets/images/ui/map_icons/map_icon_telehandler.png',
    VehicleType.heavyHaul:
        'assets/images/ui/map_icons/map_icon_heavy_haul.png',
    VehicleType.mobileCrane:
        'assets/images/ui/map_icons/map_icon_mobile_crane.png',
  };

  static String assetFor(VehicleType type) =>
      _assets[type] ?? _assets[VehicleType.excavator]!;
}

/// Compact 2D side-view technical map showing real terrain profile, soil strata,
/// mission zones, and the grounded active side-view vehicle marker.
class SideViewMiniMap extends StatelessWidget {
  const SideViewMiniMap({
    required this.vehicleType,
    required this.vehicleX,
    required this.excavationMinX,
    required this.excavationMaxX,
    required this.disposalMinX,
    required this.disposalMaxX,
    this.headingRadians = 0.0,
    this.terrainProfileOffsets = const <double>[],
    super.key,
  });

  final VehicleType vehicleType;
  final double vehicleX;
  final double excavationMinX;
  final double excavationMaxX;
  final double disposalMinX;
  final double disposalMaxX;
  final double headingRadians;
  final List<double> terrainProfileOffsets;

  /// Computes fixed world-space bounds for the active mission so vehicle movement
  /// does not shift map scale, then maps [worldX] to padded widget X coordinates.
  static ({double minWorld, double maxWorld, double markerX}) mapWorldToX({
    required double worldX,
    required double width,
    required double excavationMinX,
    required double excavationMaxX,
    required double disposalMinX,
    required double disposalMaxX,
    double paddingX = 15.0,
  }) {
    final minWorld = math.min(
      -200.0,
      math.min(excavationMinX, disposalMinX) - 250.0,
    );
    final maxWorld = math.max(
      2400.0,
      math.max(excavationMaxX, disposalMaxX) + 250.0,
    );
    final span = math.max(1.0, maxWorld - minWorld);
    final safePad = math.min(paddingX, width * 0.25);
    final usableWidth = math.max(1.0, width - safePad * 2.0);
    final norm = ((worldX - minWorld) / span).clamp(0.0, 1.0);
    return (
      minWorld: minWorld,
      maxWorld: maxWorld,
      markerX: safePad + norm * usableWidth,
    );
  }

  /// Computes local mini-map ground Y at [worldX] from [terrainProfileOffsets].
  static double _groundYAt({
    required double worldX,
    required double minWorld,
    required double maxWorld,
    required double baseGroundY,
    required double maxSoilDropPx,
    required List<double> offsets,
  }) {
    if (offsets.isEmpty) return baseGroundY;
    final span = math.max(1.0, maxWorld - minWorld);
    final t = ((worldX - minWorld) / span).clamp(0.0, 1.0);
    final fIdx = t * (offsets.length - 1);
    final i0 = fIdx.floor();
    final i1 = math.min(offsets.length - 1, i0 + 1);
    final frac = fIdx - i0;
    final worldDelta = offsets[i0] * (1.0 - frac) + offsets[i1] * frac;
    final mapDelta = (worldDelta * 0.08).clamp(-3.0, maxSoilDropPx);
    return baseGroundY + mapDelta;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0
              ? constraints.maxWidth
              : 180.0;
          const height = 32.0;
          const iconSize = 26.0;
          // In the 512x512 side-view sprites, tyres/tracks rest at y=432 (84.375%).
          const groundContactFraction = 432.0 / 512.0;
          const baseGroundY = height * 0.70;
          const maxSoilDropPx = 6.0;

          final mapped = mapWorldToX(
            worldX: vehicleX,
            width: width,
            excavationMinX: excavationMinX,
            excavationMaxX: excavationMaxX,
            disposalMinX: disposalMinX,
            disposalMaxX: disposalMaxX,
            paddingX: iconSize * 0.5 + 2.0,
          );
          final isFacingLeft = headingRadians.abs() > math.pi * 0.5;
          final markerLeft = (mapped.markerX - iconSize * 0.5)
              .clamp(0.0, math.max(0.0, width - iconSize))
              .toDouble();
          final localGroundY = _groundYAt(
            worldX: vehicleX,
            minWorld: mapped.minWorld,
            maxWorld: mapped.maxWorld,
            baseGroundY: baseGroundY,
            maxSoilDropPx: maxSoilDropPx,
            offsets: terrainProfileOffsets,
          );
          final markerTop = (localGroundY - iconSize * groundContactFraction)
              .clamp(0.0, height - iconSize)
              .toDouble();

          return ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: Stack(
              children: [
                CustomPaint(
                  size: Size(width, height),
                  painter: _SideMapPainter(
                    minWorld: mapped.minWorld,
                    maxWorld: mapped.maxWorld,
                    markerX: mapped.markerX,
                    localGroundY: localGroundY,
                    baseGroundY: baseGroundY,
                    maxSoilDropPx: maxSoilDropPx,
                    isFacingLeft: isFacingLeft,
                    excavationMinX: excavationMinX,
                    excavationMaxX: excavationMaxX,
                    disposalMinX: disposalMinX,
                    disposalMaxX: disposalMaxX,
                    terrainProfileOffsets: terrainProfileOffsets,
                  ),
                ),
                Positioned(
                  left: markerLeft,
                  top: markerTop,
                  width: iconSize,
                  height: iconSize,
                  child: Transform.scale(
                    key: const ValueKey('panel02_vehicle_marker'),
                    scaleX: isFacingLeft ? -1.0 : 1.0,
                    scaleY: 1.0,
                    child: Image.asset(
                      VehicleMapIconRegistry.assetFor(vehicleType),
                      width: iconSize,
                      height: iconSize,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SideMapPainter extends CustomPainter {
  const _SideMapPainter({
    required this.minWorld,
    required this.maxWorld,
    required this.markerX,
    required this.localGroundY,
    required this.baseGroundY,
    required this.maxSoilDropPx,
    required this.isFacingLeft,
    required this.excavationMinX,
    required this.excavationMaxX,
    required this.disposalMinX,
    required this.disposalMaxX,
    required this.terrainProfileOffsets,
  });

  final double minWorld;
  final double maxWorld;
  final double markerX;
  final double localGroundY;
  final double baseGroundY;
  final double maxSoilDropPx;
  final bool isFacingLeft;
  final double excavationMinX;
  final double excavationMaxX;
  final double disposalMinX;
  final double disposalMaxX;
  final List<double> terrainProfileOffsets;

  @override
  void paint(Canvas canvas, Size size) {
    final span = math.max(1.0, maxWorld - minWorld);
    final padX = math.min(15.0, size.width * 0.25);
    final usableWidth = math.max(1.0, size.width - padX * 2.0);
    double toX(double wx) =>
        padX + ((wx - minWorld) / span).clamp(0.0, 1.0) * usableWidth;

    // 1. Matte charcoal sky background
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0E131A),
    );

    // Subtle vertical technical grid ticks
    final gridPaint = Paint()
      ..color = IndustrialPalette.hairlineBorder.withAlpha(70)
      ..strokeWidth = 0.7;
    for (int i = 1; i < 4; i++) {
      final gx = size.width * (i / 4.0);
      canvas.drawLine(Offset(gx, 0), Offset(gx, size.height), gridPaint);
    }

    // 2. Side-view terrain surface polyline + two-tone soil cross-section
    final surfacePath = Path();
    final soilPath = Path()..moveTo(0, size.height);
    if (terrainProfileOffsets.length >= 2) {
      for (int i = 0; i < terrainProfileOffsets.length; i++) {
        final t = i / (terrainProfileOffsets.length - 1);
        final wx = minWorld + t * span;
        final sx = i == 0
            ? 0.0
            : (i == terrainProfileOffsets.length - 1 ? size.width : toX(wx));
        final sy =
            baseGroundY +
            (terrainProfileOffsets[i] * 0.08).clamp(-3.0, maxSoilDropPx);
        if (i == 0) {
          surfacePath.moveTo(sx, sy);
        } else {
          surfacePath.lineTo(sx, sy);
        }
        soilPath.lineTo(sx, sy);
      }
    } else {
      surfacePath
        ..moveTo(0, baseGroundY)
        ..lineTo(size.width, baseGroundY);
      soilPath
        ..lineTo(0, baseGroundY)
        ..lineTo(size.width, baseGroundY);
    }
    soilPath
      ..lineTo(size.width, size.height)
      ..close();

    // Topsoil layer fill
    canvas.drawPath(soilPath, Paint()..color = const Color(0xFF28211B));
    // Deeper subsoil/bedrock band
    final subsoilTop = math.min(size.height, baseGroundY + 5.0);
    canvas.drawRect(
      Rect.fromLTRB(0, subsoilTop, size.width, size.height),
      Paint()..color = const Color(0xFF1A1E26),
    );
    // Crisp terrain surface line
    canvas.drawPath(
      surfacePath,
      Paint()
        ..color = IndustrialPalette.steelHighlight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 3. Excavation zone indicator (orange site zone along ground)
    final exL = toX(excavationMinX);
    final exR = math.max(exL + 5, toX(excavationMaxX));
    canvas.drawRect(
      Rect.fromLTRB(exL, baseGroundY - 2.0, exR, baseGroundY + 3.0),
      Paint()..color = IndustrialPalette.constructionOrange.withAlpha(180),
    );

    // 4. Disposal / destination zone indicator (green zone along ground)
    final dpL = toX(disposalMinX);
    final dpR = math.max(dpL + 5, toX(disposalMaxX));
    canvas.drawRect(
      Rect.fromLTRB(dpL, baseGroundY - 2.0, dpR, baseGroundY + 3.0),
      Paint()..color = IndustrialPalette.statusSuccess.withAlpha(180),
    );

    // 5. Subtle ground contact bar + directional chevron ahead of vehicle
    canvas.drawLine(
      Offset(markerX - 9, localGroundY + 1.0),
      Offset(markerX + 9, localGroundY + 1.0),
      Paint()
        ..color = IndustrialPalette.constructionOrange.withAlpha(190)
        ..strokeWidth = 1.5,
    );
    final dir = isFacingLeft ? -1.0 : 1.0;
    final tipX = markerX + dir * 17.0;
    final baseX = markerX + dir * 13.5;
    final cy = localGroundY - 7.0;
    final arrow = Path()
      ..moveTo(tipX, cy)
      ..lineTo(baseX, cy - 2.6)
      ..lineTo(baseX, cy + 2.6)
      ..close();
    canvas.drawPath(
      arrow,
      Paint()..color = IndustrialPalette.constructionOrange,
    );

    // Outer technical hairline border
    canvas.drawRect(
      Rect.fromLTWH(0.5, 0.5, size.width - 1.0, size.height - 1.0),
      Paint()
        ..color = IndustrialPalette.hairlineBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _SideMapPainter old) =>
      old.markerX != markerX ||
      old.localGroundY != localGroundY ||
      old.isFacingLeft != isFacingLeft ||
      old.minWorld != minWorld ||
      old.maxWorld != maxWorld ||
      old.excavationMinX != excavationMinX ||
      old.disposalMinX != disposalMinX ||
      !identical(old.terrainProfileOffsets, terrainProfileOffsets);
}
