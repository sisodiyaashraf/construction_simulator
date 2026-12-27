import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'cement_mixer_v2_geometry.dart';

/// 12-frame seamless silver drum component for Cement Mixer Truck V2.
///
/// Plays the pre-rendered 12-frame cylindrical silver drum strip (`cmx_v2_drum_frame_00..11`)
/// at fixed horizontal centerline (no screen-Z rotation, no scaling, no wobble)
/// while keeping internal helical blades synchronized inside the rear mouth.
class CementMixerV2DrumComponent extends SpriteComponent {
  CementMixerV2DrumComponent({
    required this.drumFrames,
    required CementMixerV2PartPlacement placement,
  }) : super(
          sprite: drumFrames.first,
          position: CementMixerV2GeometrySpec.masterPoint(
            placement.worldX,
            placement.worldY,
          ),
          size: CementMixerV2GeometrySpec.scaledSize(drumFrames.first),
          anchor: Anchor.topLeft,
          priority: placement.renderOrder,
        ) {
    _rearMouthClipPath = _buildRearMouthClipPath(size);
  }

  final List<Sprite> drumFrames;
  late final Path _rearMouthClipPath;
  int _frameIndex = 0;
  double _drumPhaseRad = 0.0;

  final Path _bladeBodyPath = Path();
  final Path _bladeEdgePath = Path();

  int get frameIndex => _frameIndex;
  double get drumPhaseRad => _drumPhaseRad;

  static Path _buildRearMouthClipPath(Vector2 sz) {
    final w = sz.x;
    final h = sz.y;
    final cx = w * 0.058;
    final cy = h * 0.36;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: w * 0.082,
      height: h * 0.37,
    );
    const angle = 0.22;
    final c = math.cos(angle);
    final s = math.sin(angle);
    final m = Float64List.fromList([
      c, s, 0.0, 0.0,
      -s, c, 0.0, 0.0,
      0.0, 0.0, 1.0, 0.0,
      cx, cy, 0.0, 1.0,
    ]);
    return (Path()..addOval(rect)).transform(m);
  }

  static final Paint _cavityPaint = Paint()..color = const Color(0xFF10151B);
  static final Paint _bladeBodyPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _bladeEdgePaint = Paint()
    ..color = const Color(0xFFE0E7EB)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3;
  static final Paint _rimPaint = Paint()
    ..color = const Color(0xFF222A32)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2;

  void updateDrumFrame({required int frameIndex, required double phaseRad}) {
    _frameIndex = frameIndex.clamp(0, drumFrames.length - 1);
    _drumPhaseRad = phaseRad;
    sprite = drumFrames[_frameIndex];
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final w = size.x;
    final h = size.y;
    canvas.save();
    canvas.clipPath(_rearMouthClipPath);
    canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.14, h * 0.65), _cavityPaint);

    final mouthCx = w * 0.058;
    final mouthCy = h * 0.36;
    final rx = w * 0.035;
    final ry = h * 0.165;

    for (int b = 0; b < 2; b++) {
      final a0 = _drumPhaseRad + b * math.pi;
      final a1 = a0 + 1.45;
      final p0 = Offset(mouthCx + math.cos(a0) * rx * 0.95, mouthCy + math.sin(a0) * ry * 0.95);
      final ctrl = Offset(mouthCx + math.cos(a0 + 0.72) * rx * 1.05, mouthCy + math.sin(a0 + 0.72) * ry * 1.05);
      final p1 = Offset(mouthCx + math.cos(a1) * rx * 0.32, mouthCy + math.sin(a1) * ry * 0.32);

      _bladeBodyPath
        ..reset()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy)
        ..lineTo(mouthCx, mouthCy)
        ..close();

      final light = (-math.sin(a0) * 0.5 + 0.5).clamp(0.0, 1.0);
      _bladeBodyPaint.color = Color.lerp(const Color(0xFF455A64), const Color(0xFF90A4AE), light)!;
      canvas.drawPath(_bladeBodyPath, _bladeBodyPaint);

      _bladeEdgePath
        ..reset()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy);
      canvas.drawPath(_bladeEdgePath, _bladeEdgePaint);
    }
    canvas.restore();
    canvas.drawPath(_rearMouthClipPath, _rimPaint);
  }
}

/// Cylindrical silver support roller rotating around its own axle pivot.
class CementMixerV2SupportRollerComponent extends SpriteComponent {
  CementMixerV2SupportRollerComponent({
    required Sprite sprite,
    required CementMixerV2PartPlacement placement,
  }) : super(
          sprite: sprite,
          position: CementMixerV2GeometrySpec.masterPoint(
            placement.worldX + placement.pivotLocalX,
            placement.worldY + placement.pivotLocalY,
          ),
          size: CementMixerV2GeometrySpec.scaledSize(sprite),
          anchor: Anchor(
            placement.pivotLocalX / sprite.srcSize.x,
            placement.pivotLocalY / sprite.srcSize.y,
          ),
          priority: placement.renderOrder,
        );
}

/// Pin-to-pin articulated rear discharge chute + hydraulic piston for V2.
class CementMixerV2ChuteComponent extends PositionComponent {
  CementMixerV2ChuteComponent({
    required Map<String, Sprite> sprites,
    super.priority = 24,
  }) : super(anchor: Anchor.topLeft) {
    CementMixerV2PartPlacement find(String id) =>
        CementMixerV2GeometrySpec.allPlacements
            .firstWhere((p) => p.componentId == id);

    final mainCfg = find('cmx_v2_chute_main');
    final mainSp = sprites[mainCfg.componentId];
    if (mainSp != null) {
      chuteMainPart = SpriteComponent(
        sprite: mainSp,
        position: CementMixerV2GeometrySpec.masterPoint(
          CementMixerV2GeometrySpec.chutePivotMasterX,
          CementMixerV2GeometrySpec.chutePivotMasterY,
        ),
        size: CementMixerV2GeometrySpec.scaledSize(mainSp),
        anchor: Anchor(
          mainCfg.pivotLocalX / mainSp.srcSize.x,
          mainCfg.pivotLocalY / mainSp.srcSize.y,
        ),
        priority: mainCfg.renderOrder,
      );
      add(chuteMainPart!);
    }

    final extCfg = find('cmx_v2_chute_extension');
    final extSp = sprites[extCfg.componentId];
    if (extSp != null) {
      chuteExtPart = SpriteComponent(
        sprite: extSp,
        position: _baseExtPos,
        size: CementMixerV2GeometrySpec.scaledSize(extSp),
        anchor: Anchor(
          extCfg.pivotLocalX / extSp.srcSize.x,
          extCfg.pivotLocalY / extSp.srcSize.y,
        ),
        priority: extCfg.renderOrder,
      );
      add(chuteExtPart!);
    }

    final barrelCfg = find('cmx_v2_chute_hyd_barrel');
    final barrelSp = sprites[barrelCfg.componentId];
    if (barrelSp != null) {
      hydBarrelPart = SpriteComponent(
        sprite: barrelSp,
        position: _hydBasePinWorld,
        size: CementMixerV2GeometrySpec.scaledSize(barrelSp),
        anchor: Anchor(
          barrelCfg.pivotLocalX / barrelSp.srcSize.x,
          barrelCfg.pivotLocalY / barrelSp.srcSize.y,
        ),
        priority: barrelCfg.renderOrder,
      );
      add(hydBarrelPart!);
    }

    final pistonCfg = find('cmx_v2_chute_hyd_piston');
    final pistonSp = sprites[pistonCfg.componentId];
    if (pistonSp != null) {
      hydPistonPart = SpriteComponent(
        sprite: pistonSp,
        position: _hydRodPinWorld,
        size: CementMixerV2GeometrySpec.scaledSize(pistonSp),
        anchor: Anchor(
          pistonCfg.pivotLocalX / pistonSp.srcSize.x,
          pistonCfg.pivotLocalY / pistonSp.srcSize.y,
        ),
        priority: pistonCfg.renderOrder,
      );
      add(hydPistonPart!);
    }
  }

  SpriteComponent? chuteMainPart;
  SpriteComponent? chuteExtPart;
  SpriteComponent? hydBarrelPart;
  SpriteComponent? hydPistonPart;

  static final Vector2 _chutePivotWorld = CementMixerV2GeometrySpec.masterPoint(
    CementMixerV2GeometrySpec.chutePivotMasterX,
    CementMixerV2GeometrySpec.chutePivotMasterY,
  );
  static final Vector2 _baseExtPos = CementMixerV2GeometrySpec.masterPoint(
    CementMixerV2GeometrySpec.chuteExtHingeMasterX,
    CementMixerV2GeometrySpec.chuteExtHingeMasterY,
  );
  static final Vector2 _hydBasePinWorld = CementMixerV2GeometrySpec.masterPoint(
    CementMixerV2GeometrySpec.chuteHydBasePinMasterX,
    CementMixerV2GeometrySpec.chuteHydBasePinMasterY,
  );
  static final Vector2 _hydRodPinWorld = CementMixerV2GeometrySpec.masterPoint(
    CementMixerV2GeometrySpec.chuteHydRodPinMasterX,
    CementMixerV2GeometrySpec.chuteHydRodPinMasterY,
  );
  static final double _restHydAngle = math.atan2(
    _hydRodPinWorld.y - _hydBasePinWorld.y,
    _hydRodPinWorld.x - _hydBasePinWorld.x,
  );

  static Vector2 _rotateAroundPivot(Vector2 p, Vector2 pivot, double angleRad) {
    final dx = p.x - pivot.x;
    final dy = p.y - pivot.y;
    final c = math.cos(angleRad);
    final s = math.sin(angleRad);
    return Vector2(pivot.x + dx * c - dy * s, pivot.y + dx * s + dy * c);
  }

  void updateChute({required double chuteDeployRatio}) {
    final t = chuteDeployRatio.clamp(0.0, 1.0);
    final pitchRad = -0.22 * t;
    chuteMainPart?.angle = pitchRad;
    if (chuteExtPart != null) {
      chuteExtPart!
        ..position = _rotateAroundPivot(_baseExtPos, _chutePivotWorld, pitchRad)
        ..angle = pitchRad + 0.26 * t;
    }
    final rotatedRod = _rotateAroundPivot(_hydRodPinWorld, _chutePivotWorld, pitchRad);
    final curAngle = math.atan2(rotatedRod.y - _hydBasePinWorld.y, rotatedRod.x - _hydBasePinWorld.x);
    final deltaAngle = curAngle - _restHydAngle;
    hydBarrelPart?.angle = deltaAngle;
    if (hydPistonPart != null) {
      hydPistonPart!
        ..position = rotatedRod
        ..angle = deltaAngle;
    }
  }
}

/// Complete Cement Mixer Truck V2 modular assembly root.
class CementMixerV2AssemblyRoot extends PositionComponent {
  CementMixerV2AssemblyRoot({
    required Map<String, Sprite> sprites,
    required List<Sprite> drumFrames,
    super.priority = 1,
  }) : super(anchor: Anchor.topLeft) {
    final wheelIds = {'cmx_v2_wheel_rear', 'cmx_v2_wheel_mid', 'cmx_v2_wheel_front'};
    final chuteIds = {
      'cmx_v2_chute_main',
      'cmx_v2_chute_extension',
      'cmx_v2_chute_hyd_barrel',
      'cmx_v2_chute_hyd_piston',
    };

    for (final p in CementMixerV2GeometrySpec.allPlacements) {
      final sp = sprites[p.componentId];
      if (sp == null) continue;

      if (wheelIds.contains(p.componentId)) {
        final w = SpriteComponent(
          sprite: sp,
          position: CementMixerV2GeometrySpec.masterPoint(
            p.worldX + p.pivotLocalX,
            p.worldY + p.pivotLocalY,
          ),
          size: CementMixerV2GeometrySpec.scaledSize(sp),
          anchor: Anchor(p.pivotLocalX / sp.srcSize.x, p.pivotLocalY / sp.srcSize.y),
          priority: p.renderOrder,
        );
        wheels.add(w);
        add(w);
      } else if (p.componentId == 'cmx_v2_drum_master') {
        drumPart = CementMixerV2DrumComponent(drumFrames: drumFrames, placement: p);
        add(drumPart!);
      } else if (p.componentId == 'cmx_v2_rear_support_roller') {
        rearRoller = CementMixerV2SupportRollerComponent(sprite: sp, placement: p);
        add(rearRoller!);
      } else if (p.componentId == 'cmx_v2_front_support_roller') {
        frontRoller = CementMixerV2SupportRollerComponent(sprite: sp, placement: p);
        add(frontRoller!);
      } else if (!chuteIds.contains(p.componentId)) {
        final rigid = SpriteComponent(
          sprite: sp,
          position: CementMixerV2GeometrySpec.masterPoint(p.worldX, p.worldY),
          size: CementMixerV2GeometrySpec.scaledSize(sp),
          anchor: Anchor.topLeft,
          priority: p.renderOrder,
        );
        rigidParts[p.componentId] = rigid;
        add(rigid);
      }
    }

    chuteComponent = CementMixerV2ChuteComponent(sprites: sprites, priority: 24);
    add(chuteComponent);
  }

  final List<SpriteComponent> wheels = [];
  final Map<String, SpriteComponent> rigidParts = {};
  CementMixerV2DrumComponent? drumPart;
  CementMixerV2SupportRollerComponent? rearRoller;
  CementMixerV2SupportRollerComponent? frontRoller;
  late final CementMixerV2ChuteComponent chuteComponent;

  void updatePose({
    required double wheelAngleRad,
    required int drumFrameIndex,
    required double drumPhaseRad,
    required double rearRollerAngleRad,
    required double frontRollerAngleRad,
    required double chuteDeployRatio,
  }) {
    for (final w in wheels) {
      w.angle = wheelAngleRad;
    }
    drumPart?.updateDrumFrame(frameIndex: drumFrameIndex, phaseRad: drumPhaseRad);
    rearRoller?.angle = rearRollerAngleRad;
    frontRoller?.angle = frontRollerAngleRad;
    chuteComponent.updateChute(chuteDeployRatio: chuteDeployRatio);
  }
}
