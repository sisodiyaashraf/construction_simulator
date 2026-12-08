import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'mission_manager.dart';
import 'mission_state.dart';

/// World-space renderer for the Excavation Target Zone and Soil Disposal Zone.
///
/// Anchored strictly to world coordinates so zones move accurately with the
/// camera, display target depth relative to actual terrain, and render distinct
/// boundary pylons & world labels without distorting physical terrain geometry.
class MissionZonesComponent extends PositionComponent {
  MissionZonesComponent({
    required this.missionManager,
    super.priority = 4,
  }) : super(position: Vector2.zero());

  final MissionManager missionManager;

  static final Paint _excavFillActivePaint = Paint()
    ..color = const Color(0x22FFB300)
    ..style = PaintingStyle.fill;
  static final Paint _excavFillDonePaint = Paint()
    ..color = const Color(0x224CAF50)
    ..style = PaintingStyle.fill;
  static final Paint _excavBorderPaint = Paint()
    ..color = const Color(0xCCFFB300)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;
  static final Paint _excavDoneBorderPaint = Paint()
    ..color = const Color(0xCC66BB6A)
    ..strokeWidth = 2.2
    ..style = PaintingStyle.stroke;

  static final Paint _disposalFillPaint = Paint()
    ..color = const Color(0x284CAF50)
    ..style = PaintingStyle.fill;
  static final Paint _disposalPadPaint = Paint()
    ..color = const Color(0xDD43A047)
    ..strokeWidth = 4.0
    ..style = PaintingStyle.stroke;

  static final Paint _pylonPolePaint = Paint()
    ..color = const Color(0xFF263238)
    ..strokeWidth = 4.0;
  static final Paint _pylonAmberPaint = Paint()
    ..color = const Color(0xFFFFB300);
  static final Paint _pylonGreenPaint = Paint()
    ..color = const Color(0xFF66BB6A);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final cfg = missionManager.config;
    final progress = missionManager.progress;

    _renderExcavationZone(canvas, cfg, progress);
    _renderDisposalZone(canvas, cfg, progress);
  }

  void _renderExcavationZone(
    Canvas canvas,
    dynamic cfg,
    dynamic progress,
  ) {
    final zone = cfg.excavationZone;
    final left = zone.minX;
    final right = zone.maxX;
    final top = zone.baseGroundY;
    final bottom = zone.targetBottomY;
    final isDepthDone = progress.isDepthMet(cfg) && progress.isExcavationVolumeMet(cfg);
    final borderPaint = isDepthDone ? _excavDoneBorderPaint : _excavBorderPaint;

    // Translucent target depth blueprint region drawn over ground cross-section
    canvas.drawRect(
      Rect.fromLTRB(left, top, right, bottom),
      isDepthDone ? _excavFillDonePaint : _excavFillActivePaint,
    );

    // Subtle diagonal blueprint hatch lines for visual distinction
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(left, top, right, bottom));
    final hatchPaint = Paint()
      ..color = (isDepthDone
          ? const Color(0x2266BB6A)
          : const Color(0x1FFFB300))
      ..strokeWidth = 1.2;
    for (double x = left - zone.targetDepthPx; x < right + 20.0; x += 28.0) {
      canvas.drawLine(
        Offset(x, bottom),
        Offset(x + zone.targetDepthPx, top),
        hatchPaint,
      );
    }
    canvas.restore();

    // Dashed vertical left/right boundaries and horizontal target depth line
    _drawDashedLine(canvas, Offset(left, top), Offset(left, bottom), borderPaint);
    _drawDashedLine(canvas, Offset(right, top), Offset(right, bottom), borderPaint);
    _drawDashedLine(
      canvas,
      Offset(left, bottom),
      Offset(right, bottom),
      borderPaint,
      dash: 10.0,
      gap: 6.0,
    );

    // Boundary construction stakes above ground
    _drawPylon(canvas, left, top, isGreen: isDepthDone);
    _drawPylon(canvas, right, top, isGreen: isDepthDone);

    // Target depth label centered along the bottom guide line
    final depthPct = (progress.depthRatio(cfg) * 100.0).round();
    final excPct = (progress.excavationRatio(cfg) * 100.0).round();
    final statusBadge = progress.state == MissionState.briefing
        ? 'READY'
        : '${math.min(depthPct, excPct)}%';

    _drawWorldTag(
      canvas,
      centerX: zone.centerX,
      bottomY: top - 28.0,
      text: 'EXCAVATE PIT  |  DEPTH ${zone.targetDepthPx.toStringAsFixed(0)}px  |  $statusBadge',
      accentColor: isDepthDone ? const Color(0xFF66BB6A) : const Color(0xFFFFB300),
    );
    _drawWorldTag(
      canvas,
      centerX: zone.centerX,
      bottomY: bottom + 18.0,
      text:
          'TARGET DEPTH: ${progress.maxDepthAchievedPx.toStringAsFixed(0)} / ${zone.targetDepthPx.toStringAsFixed(0)} px',
      accentColor: progress.isDepthMet(cfg)
          ? const Color(0xFF66BB6A)
          : const Color(0xFFFFCA28),
      fontSize: 9.5,
    );
  }

  void _renderDisposalZone(
    Canvas canvas,
    dynamic cfg,
    dynamic progress,
  ) {
    final zone = cfg.disposalZone;
    final left = zone.minX;
    final right = zone.maxX;
    final baseY = zone.baseGroundY;
    final isDone = progress.isDisposalVolumeMet(cfg);

    // Ground pad marker strip across the disposal zone
    canvas.drawRect(
      Rect.fromLTRB(left, baseY - 10.0, right, baseY + 6.0),
      _disposalFillPaint,
    );
    canvas.drawLine(
      Offset(left, baseY + 1.0),
      Offset(right, baseY + 1.0),
      _disposalPadPaint,
    );

    // Chevron/hash pad stripes along ground line
    final stripePaint = Paint()
      ..color = const Color(0xAA81C784)
      ..strokeWidth = 2.0;
    for (double x = left + 12.0; x < right - 8.0; x += 26.0) {
      canvas.drawLine(
        Offset(x, baseY - 6.0),
        Offset(x + 8.0, baseY + 4.0),
        stripePaint,
      );
    }

    _drawPylon(canvas, left, baseY, isGreen: true);
    _drawPylon(canvas, right, baseY, isGreen: true);

    _drawWorldTag(
      canvas,
      centerX: zone.centerX,
      bottomY: baseY - 28.0,
      text:
          '${zone.label}  |  ${progress.disposedVolume.toStringAsFixed(0)} / ${cfg.requiredVolume.toStringAsFixed(0)}',
      accentColor: isDone ? const Color(0xFF69F0AE) : const Color(0xFF66BB6A),
    );
  }

  void _drawPylon(
    Canvas canvas,
    double x,
    double groundY, {
    required bool isGreen,
  }) {
    canvas.drawLine(
      Offset(x, groundY + 2.0),
      Offset(x, groundY - 34.0),
      _pylonPolePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 5.0, groundY - 36.0, 10.0, 14.0),
        const Radius.circular(2.0),
      ),
      isGreen ? _pylonGreenPaint : _pylonAmberPaint,
    );
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    double dash = 8.0,
    double gap = 5.0,
  }) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len <= 0.001) return;
    final ux = dx / len;
    final uy = dy / len;
    double dist = 0.0;
    while (dist < len) {
      final next = math.min(len, dist + dash);
      canvas.drawLine(
        Offset(start.dx + ux * dist, start.dy + uy * dist),
        Offset(start.dx + ux * next, start.dy + uy * next),
        paint,
      );
      dist = next + gap;
    }
  }

  void _drawWorldTag(
    Canvas canvas, {
    required double centerX,
    required double bottomY,
    required String text,
    required Color accentColor,
    double fontSize = 10.0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: accentColor,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();

    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, bottomY - tp.height * 0.5),
        width: tp.width + 14.0,
        height: tp.height + 6.0,
      ),
      const Radius.circular(4.0),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = const Color(0xCC121922),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color = accentColor.withAlpha(180)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    tp.paint(
      canvas,
      Offset(centerX - tp.width * 0.5, bottomY - tp.height),
    );
  }
}
