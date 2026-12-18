import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../data/repositories/game_asset_repository.dart';

/// Modular Flame component for the Heavy Haul Tractor Truck.
///
/// Manages tractor chassis, driver cabin, counterweight, mudguards, steer & rear tandem wheels,
/// fuel tank, exhaust stack, lights, side mirror, fifth wheel coupling, and air tanks.
class HeavyHaulTractorComponent extends PositionComponent {
  HeavyHaulTractorComponent({
    this.componentSprites,
    this.masterScale = 0.20,
    super.position,
    super.size,
    super.anchor = Anchor.center,
  });

  Map<String, Sprite>? componentSprites;
  double masterScale;
  double truckWheelAngleRad = 0.0;

  Sprite? _getSprite(String key) {
    if (componentSprites == null) return null;
    return componentSprites![key] ?? componentSprites!['heavyhaul_$key'];
  }

  @override
  void render(Canvas canvas) {
    final s = masterScale;

    // Helper to render component sprite relative to tractor hitch pin origin (0, 0)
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
      // Master hitch pin is at (1470.0, 840.0)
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

    final chassisSprite = _getSprite(GameAssetRepository.idHeavyHaulChassis) ?? _getSprite('chassis');
    final cabSprite = _getSprite(GameAssetRepository.idHeavyHaulCab) ?? _getSprite('cab');
    final counterweightSprite = _getSprite('counterweight') ?? _getSprite('heavy_haul_counterweight');
    final fMudguardSprite = _getSprite('front_mudguard') ?? _getSprite('heavy_haul_front_mudguard');
    final rMudguardSprite = _getSprite('rear_mudguard') ?? _getSprite('heavy_haul_rear_mudguard');
    final fuelTankSprite = _getSprite('fuel_tank') ?? _getSprite('heavy_haul_fuel_tank');
    final exhaustSprite = _getSprite('exhaust_stack') ?? _getSprite('heavy_haul_exhaust_stack');
    final headlightsSprite = _getSprite('headlights') ?? _getSprite('heavy_haul_headlights');
    final rearLightsSprite = _getSprite('rear_lights') ?? _getSprite('heavy_haul_rear_lights');
    final sideMirrorSprite = _getSprite('side_mirror') ?? _getSprite('heavy_haul_side_mirror');
    final fifthWheelSprite = _getSprite('fifth_wheel') ?? _getSprite('heavy_haul_fifth_wheel');
    final airTanksSprite = _getSprite('air_tanks') ?? _getSprite('heavy_haul_air_tanks');

    final fWheelSprite = _getSprite(GameAssetRepository.idHeavyHaulWheel) ?? _getSprite('front_wheel');
    final rWheel1Sprite = _getSprite('rear_wheel_01') ?? fWheelSprite;
    final rWheel2Sprite = _getSprite('rear_wheel_02') ?? fWheelSprite;

    // 1. Wheels (Rear tandem 2, Rear tandem 1, Front steer)
    renderPart(rWheel2Sprite, 1380.0, 909.5, 189.0, 188.5, 378.0, 377.0, rotation: truckWheelAngleRad);
    renderPart(rWheel1Sprite, 1560.0, 909.5, 189.0, 188.5, 378.0, 377.0, rotation: truckWheelAngleRad);
    renderPart(fWheelSprite, 2220.5, 955.5, 142.5, 142.5, 285.0, 285.0, rotation: truckWheelAngleRad);

    // 2. Air Tanks & Counterweight
    renderPart(airTanksSprite, 1576.0, 925.5, 38.0, 72.5, 146.0, 70.0);
    renderPart(counterweightSprite, 1286.0, 856.0, 33.0, 38.0, 96.0, 86.0);

    // 3. Tractor Chassis Frame Rail & Rear Mudguard
    renderPart(chassisSprite, 1576.0, 925.5, 328.0, 287.5, 1196.0, 385.0);
    renderPart(rMudguardSprite, 1576.0, 925.5, 339.0, 224.5, 498.0, 213.0);

    // 4. Fuel Tank
    renderPart(fuelTankSprite, 1796.0, 896.0, 118.0, 43.0, 216.0, 96.0);

    // 5. Driver Cabin
    renderPart(cabSprite, 1896.0, 756.0, 303.0, 378.0, 476.0, 401.0);

    // 6. Front Mudguard & Side Mirror
    renderPart(fMudguardSprite, 2236.0, 971.5, 178.0, 223.5, 356.0, 206.0);
    renderPart(sideMirrorSprite, 1896.0, 756.0, -111.0, 323.0, 74.0, 162.0);

    // 7. Exhaust Stack, Headlights & Rear Lights
    renderPart(exhaustSprite, 2076.0, 656.0, 29.0, 248.0, 72.0, 306.0);
    renderPart(headlightsSprite, 2406.0, 786.0, 28.0, 38.0, 76.0, 66.0);
    renderPart(rearLightsSprite, 1306.0, 846.0, 32.0, 37.0, 49.0, 79.0);

    // 8. Fifth Wheel Hitch
    renderPart(fifthWheelSprite, 1486.0, 856.0, 93.0, 35.0, 186.0, 64.0);
  }
}
