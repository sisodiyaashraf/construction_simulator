import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../data/repositories/game_asset_repository.dart';
import 'lowboy_cargo_type.dart';

/// Modular Flame component for the Lowboy Equipment Trailer.
///
/// Manages trailer main frame, gooseneck, deck, landing leg, axle bogie, mudguard,
/// tri-axle wheels, hydraulic ramps, ramp cylinder/piston, tail lights, and equipment cargo.
class LowboyTrailerComponent extends PositionComponent {
  LowboyTrailerComponent({
    this.componentSprites,
    this.masterScale = 0.20,
    super.position,
    super.size,
    super.anchor = Anchor.center,
  });

  Map<String, Sprite>? componentSprites;
  double masterScale;
  double trailerWheelAngleRad = 0.0;
  double rampDeployRatio = 0.0;

  LowboyCargoType cargoType = LowboyCargoType.compactExcavator;
  bool isCargoLoaded = false;
  bool isCargoSecured = false;
  double cargoAnimProgress = 1.0; // 0.0 = ground ramp exit, 1.0 = deck anchor

  Sprite? _getSprite(String key) {
    if (componentSprites == null) return null;
    return componentSprites![key] ?? componentSprites!['lowboy_$key'];
  }

  void _renderHydraulicPair(
    Canvas canvas,
    Offset basePin,
    Offset headPin,
    Sprite? cylSprite,
    Vector2 cylPivot,
    Vector2 cylSize,
    Sprite? pisSprite,
    Vector2 pisPivot,
    Vector2 pisSize,
    double s,
  ) {
    final dx = headPin.dx - basePin.dx;
    final dy = headPin.dy - basePin.dy;
    final angle = math.atan2(dy, dx);

    if (cylSprite != null) {
      canvas.save();
      canvas.translate(basePin.dx, basePin.dy);
      canvas.rotate(angle);
      cylSprite.render(
        canvas,
        position: Vector2(-cylPivot.x * s, -cylPivot.y * s),
        size: Vector2(cylSize.x * s, cylSize.y * s),
      );
      canvas.restore();
    }

    if (pisSprite != null) {
      canvas.save();
      canvas.translate(headPin.dx, headPin.dy);
      canvas.rotate(angle + math.pi);
      final tailOffsetX = pisSize.x - pisPivot.x;
      pisSprite.render(
        canvas,
        position: Vector2(-tailOffsetX * s, -pisPivot.y * s),
        size: Vector2(pisSize.x * s, pisSize.y * s),
      );
      canvas.restore();
    }
  }

  @override
  void render(Canvas canvas) {
    final s = masterScale;

    // Helper to render component sprite relative to gooseneck kingpin origin (0, 0)
    void renderPart(
      Sprite? sprite,
      double masterX,
      double masterY,
      double pivotX,
      double pivotY,
      double width,
      double height, {
      double rotation = 0.0,
    }) {
      if (sprite == null) return;
      canvas.save();
      // Gooseneck kingpin is at (1470.0, 840.0) on master canvas
      final dx = (masterX - 1470.0) * s;
      final dy = (masterY - 840.0) * s;
      canvas.translate(dx, dy);
      if (rotation != 0.0) {
        canvas.rotate(rotation);
      }
      sprite.render(
        canvas,
        position: Vector2(-pivotX * s, -pivotY * s),
        size: Vector2(width * s, height * s),
      );
      canvas.restore();
    }

    final gooseneckSprite = _getSprite(GameAssetRepository.idLowboyGooseneck) ?? _getSprite('gooseneck');
    final deckSprite = _getSprite(GameAssetRepository.idLowboyDeck) ?? _getSprite('deck');
    final frameSprite = _getSprite('main_frame') ?? _getSprite('lowboy_trailer_main_frame');
    final landingLegSprite = _getSprite('landing_leg') ?? _getSprite('lowboy_trailer_landing_leg');
    final bogieSprite = _getSprite('axle_bogie') ?? _getSprite('lowboy_trailer_axle_bogie');
    final mudguardSprite = _getSprite('mudguard') ?? _getSprite('lowboy_trailer_mudguard');
    final rampLeftSprite = _getSprite(GameAssetRepository.idLowboyRamp) ?? _getSprite('ramp_left');
    final rampRightSprite = _getSprite('ramp_right') ?? rampLeftSprite;
    final rampCylSprite = _getSprite('ramp_cylinder') ?? _getSprite('lowboy_trailer_ramp_cylinder');
    final rampPisSprite = _getSprite('ramp_piston') ?? _getSprite('lowboy_trailer_ramp_piston');
    final tailLightsSprite = _getSprite('tail_lights') ?? _getSprite('lowboy_trailer_tail_lights');

    final trWheelSprite = _getSprite(GameAssetRepository.idLowboyWheel) ?? _getSprite('wheel_01');
    final trWheel2Sprite = _getSprite('wheel_02') ?? trWheelSprite;
    final trWheel3Sprite = _getSprite('wheel_03') ?? trWheelSprite;

    final cargoBeamsSprite = _getSprite('cargo_steel_beams');
    final cargoPipeSprite = _getSprite('cargo_concrete_pipe');
    final cargoExcavatorSprite = _getSprite('cargo_excavator_compact');

    // 1. Landing Leg & Main Frame
    renderPart(landingLegSprite, 1226.0, 966.0, 43.0, 8.0, 86.0, 152.0);
    renderPart(frameSprite, 796.0, 976.0, 538.0, 48.0, 996.0, 96.0);

    // 2. Gooseneck Coupler & Deck Beam
    renderPart(gooseneckSprite, 1486.0, 856.0, 268.0, 81.0, 298.0, 219.0);
    renderPart(deckSprite, 1016.0, 976.0, 238.0, 18.0, 476.0, 66.0);

    // 3. Axle Bogies & Tri-Axle Trailer Wheels
    renderPart(bogieSprite, 736.0, 971.5, 478.0, 49.5, 556.0, 99.0);
    renderPart(mudguardSprite, 736.0, 971.5, 498.0, 333.5, 596.0, 316.0);

    renderPart(trWheel3Sprite, 360.5, 955.5, 142.5, 142.5, 285.0, 285.0, rotation: trailerWheelAngleRad);
    renderPart(trWheel2Sprite, 540.5, 955.5, 142.5, 142.5, 285.0, 285.0, rotation: trailerWheelAngleRad);
    renderPart(trWheelSprite, 720.5, 955.5, 142.5, 142.5, 285.0, 285.0, rotation: trailerWheelAngleRad);

    // 4. Tail Lights
    renderPart(tailLightsSprite, 276.0, 996.0, 32.0, 57.0, 50.0, 72.0);

    // 5. Hydraulic Ramps (Left & Right independent sprites hinged at master 276.0, 996.0)
    final rampAngle = -rampDeployRatio * 1.65;
    renderPart(rampLeftSprite, 276.0, 996.0, 42.0, 247.0, 74.0, 276.0, rotation: rampAngle);
    renderPart(rampRightSprite, 276.0, 996.0, 32.0, 247.0, 74.0, 276.0, rotation: rampAngle);

    // 6. Ramp Hydraulic Cylinder & Piston (Dynamic Kinematic Linkage)
    Offset masterToLocal(double mx, double my) {
      return Offset((mx - 1470.0) * s, (my - 840.0) * s);
    }

    final cylBase = masterToLocal(326.0, 946.0);
    final hingeOffset = masterToLocal(276.0, 996.0);

    final headRelHingeX = -50.0 * s;
    final headRelHingeY = 40.0 * s;
    final cosR = math.cos(rampAngle);
    final sinR = math.sin(rampAngle);

    final dynamicPisHead = Offset(
      hingeOffset.dx + headRelHingeX * cosR - headRelHingeY * sinR,
      hingeOffset.dy + headRelHingeX * sinR + headRelHingeY * cosR,
    );

    _renderHydraulicPair(
      canvas,
      cylBase,
      dynamicPisHead,
      rampCylSprite, Vector2(58.0, 33.0), Vector2(106.0, 60.0),
      rampPisSprite, Vector2(28.0, 28.0), Vector2(96.0, 54.0),
      s,
    );

    // 7. Equipment Cargo Rendering on Lowboy Deck
    if (isCargoLoaded || cargoAnimProgress > 0.0) {
      final p = cargoAnimProgress.clamp(0.0, 1.0);
      final masterCargoX = 180.0 + (1016.0 - 180.0) * p;
      final masterCargoY = 1098.0 + (976.0 - 1098.0) * p;
      // Pitch cargo smoothly along the deployed ramp incline before settling flat on deck
      final rampClimbPitch = p < 0.48
          ? -0.18 * (1.0 - (p / 0.48))
          : 0.0;

      Sprite? targetSprite;
      double pivotX = 238.0;
      double pivotY = 66.0;
      double width = 476.0;
      double height = 180.0;

      switch (cargoType) {
        case LowboyCargoType.compactExcavator:
          targetSprite = cargoExcavatorSprite ?? _getSprite('cargo_excavator_compact');
          pivotX = 582.0;
          pivotY = 110.0;
          width = 1164.0;
          height = 220.0;
          break;
        case LowboyCargoType.steelBeams:
          targetSprite = cargoBeamsSprite ?? _getSprite('cargo_steel_beams');
          pivotX = 198.0;
          pivotY = 130.0;
          width = 396.0;
          height = 146.0;
          break;
        case LowboyCargoType.concretePipe:
          targetSprite = cargoPipeSprite ?? _getSprite('cargo_concrete_pipe');
          pivotX = 158.0;
          pivotY = 193.0;
          width = 316.0;
          height = 210.0;
          break;
      }

      if (targetSprite != null) {
        renderPart(
          targetSprite,
          masterCargoX,
          masterCargoY,
          pivotX,
          pivotY,
          width,
          height,
          rotation: rampClimbPitch,
        );
      } else {
        // Fallback cargo visual block
        final cargoPaint = Paint()
          ..color = isCargoSecured ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
        final cargoOffset = masterToLocal(masterCargoX, masterCargoY);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cargoOffset.dx - 120 * s, cargoOffset.dy - 60 * s, 240 * s, 60 * s),
            const Radius.circular(4),
          ),
          cargoPaint,
        );
      }

      // Tie-Down Restraint Straps when secured
      if (isCargoSecured && p >= 0.99) {
        final strapPaint = Paint()
          ..color = Colors.amber
          ..strokeWidth = 3.5 * s
          ..style = PaintingStyle.stroke;

        final cargoOffset = masterToLocal(1016.0, 976.0);
        final deckLeftX = cargoOffset.dx - (width * 0.4) * s;
        final deckRightX = cargoOffset.dx + (width * 0.4) * s;
        final deckY = cargoOffset.dy;
        final cargoTopY = cargoOffset.dy - (height * 0.45) * s;

        // Front tie-down strap
        canvas.drawLine(Offset(deckLeftX - 15 * s, deckY), Offset(deckLeftX + 25 * s, cargoTopY), strapPaint);
        // Rear tie-down strap
        canvas.drawLine(Offset(deckRightX + 15 * s, deckY), Offset(deckRightX - 25 * s, cargoTopY), strapPaint);
      }
    }
  }
}
