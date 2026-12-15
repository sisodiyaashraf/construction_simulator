import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/backhoe_loader/backhoe_loader_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_scale_config.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 4.4 — Vehicle Scale, Wheel Spacing & Ground-Contact Calibration', () {
    test('VehicleScaleConfig defines valid finite dimensions and preserves Excavator benchmark', () {
      final excavator = ExcavatorComponent();
      expect(ExcavatorComponent.realSpriteWorldScale, closeTo(0.185, 1e-6));
      expect(excavator.size.x, VehicleScaleConfig.excavatorReference.componentWidth);
      expect(excavator.size.y, VehicleScaleConfig.excavatorReference.componentHeight);
      expect(excavator.anchor, Anchor.bottomCenter);

      for (final cfg in VehicleScaleConfig.calibratedFleet) {
        expect(cfg.renderScale, greaterThan(0.0));
        expect(cfg.componentWidth, greaterThanOrEqualTo(400.0));
        expect(cfg.componentHeight, greaterThanOrEqualTo(200.0));
        expect(cfg.frontWheelRadiusPx, greaterThan(20.0));
        expect(cfg.rearWheelRadiusPx, greaterThan(20.0));
        expect(cfg.groundContactYOffset, 0.0);
        expect(cfg.axleOffsetsX.length, greaterThanOrEqualTo(2));
      }
    });

    test('Adjacent wheels on every calibrated vehicle have positive air separation and zero overlap', () {
      // Dump Truck tandem rear tyres: 77.76 px spacing vs 63.36 px tyre diameter (+14.40 px clear gap)
      const dtCfg = VehicleScaleConfig.dumpTruck;
      expect(dtCfg.axleOffsetsX.length, 3);
      final dtRearSpacing = (dtCfg.axleOffsetsX[1] - dtCfg.axleOffsetsX[0]).abs();
      expect(dtRearSpacing, greaterThan(dtCfg.rearWheelDiameterPx + 10.0));
      expect(
        (dtCfg.axleOffsetsX[2] - dtCfg.axleOffsetsX[1]).abs(),
        greaterThan(dtCfg.frontWheelRadiusPx + dtCfg.rearWheelRadiusPx + 20.0),
      );

      // Telehandler wheelbase
      const thCfg = VehicleScaleConfig.telehandler;
      expect(
        (thCfg.axleOffsetsX[1] - thCfg.axleOffsetsX[0]).abs(),
        greaterThan(thCfg.frontWheelDiameterPx + 50.0),
      );

      // Backhoe Loader asymmetric wheel radii (37.84 rear, 27.52 front) & wheelbase
      const bhCfg = VehicleScaleConfig.backhoeLoader;
      expect(bhCfg.rearWheelRadiusPx, greaterThan(bhCfg.frontWheelRadiusPx));
      expect(
        (bhCfg.axleOffsetsX[1] - bhCfg.axleOffsetsX[0]).abs(),
        greaterThan(bhCfg.rearWheelRadiusPx + bhCfg.frontWheelRadiusPx + 40.0),
      );

      // Heavy Haul tractor tandem & trailer tri-axle separation
      const hhCfg = VehicleScaleConfig.heavyHaul;
      for (int i = 0; i < hhCfg.axleOffsetsX.length - 1; i++) {
        expect(
          hhCfg.axleOffsetsX[i + 1] - hhCfg.axleOffsetsX[i],
          greaterThan(hhCfg.frontWheelDiameterPx + 5.0),
        );
      }
      for (int i = 0; i < hhCfg.secondaryAxleOffsetsX.length - 1; i++) {
        expect(
          hhCfg.secondaryAxleOffsetsX[i + 1] - hhCfg.secondaryAxleOffsetsX[i],
          greaterThan(hhCfg.secondaryWheelDiameterPx + 5.0),
        );
      }

      // Mobile Crane 4-axle carrier separation
      const mcCfg = VehicleScaleConfig.mobileCrane;
      for (int i = 0; i < mcCfg.axleOffsetsX.length - 1; i++) {
        expect(
          mcCfg.axleOffsetsX[i + 1] - mcCfg.axleOffsetsX[i],
          greaterThan(mcCfg.frontWheelDiameterPx + 5.0),
        );
      }
    });

    test('Vehicle component bounds, wheel radii, and bottomCenter anchors match VehicleScaleConfig', () {
      final dumpTruck = DumpTruckComponent();
      final telehandler = TelehandlerComponent();
      final backhoe = BackhoeLoaderComponent();
      final heavyHaul = HeavyHaulComponent();
      final crane = MobileCraneComponent();

      expect(dumpTruck.size, Vector2(VehicleScaleConfig.dumpTruck.componentWidth, VehicleScaleConfig.dumpTruck.componentHeight));
      expect(DumpTruckComponent.wheelRadiusPx, VehicleScaleConfig.dumpTruck.frontWheelRadiusPx);
      expect(dumpTruck.anchor, Anchor.bottomCenter);

      expect(telehandler.size, Vector2(VehicleScaleConfig.telehandler.componentWidth, VehicleScaleConfig.telehandler.componentHeight));
      expect(TelehandlerComponent.wheelRadiusPx, VehicleScaleConfig.telehandler.frontWheelRadiusPx);
      expect(telehandler.anchor, Anchor.bottomCenter);

      expect(backhoe.size, Vector2(VehicleScaleConfig.backhoeLoader.componentWidth, VehicleScaleConfig.backhoeLoader.componentHeight));
      expect(BackhoeLoaderComponent.wheelRadiusPx, VehicleScaleConfig.backhoeLoader.rearWheelRadiusPx);
      expect(backhoe.anchor, Anchor.bottomCenter);

      expect(heavyHaul.size, Vector2(VehicleScaleConfig.heavyHaul.componentWidth, VehicleScaleConfig.heavyHaul.componentHeight));
      expect(HeavyHaulComponent.truckWheelRadiusPx, VehicleScaleConfig.heavyHaul.frontWheelRadiusPx);
      expect(HeavyHaulComponent.trailerWheelRadiusPx, VehicleScaleConfig.heavyHaul.secondaryWheelRadiusPx);
      expect(heavyHaul.anchor, Anchor.bottomCenter);

      expect(crane.size, Vector2(VehicleScaleConfig.mobileCrane.componentWidth, VehicleScaleConfig.mobileCrane.componentHeight));
      expect(MobileCraneComponent.wheelRadiusPx, VehicleScaleConfig.mobileCrane.frontWheelRadiusPx);
      expect(crane.anchor, Anchor.bottomCenter);

      // Heavy Haul + Lowboy longest in fleet; all vehicles grounded at groundSurfaceY
      expect(heavyHaul.size.x, greaterThan(dumpTruck.size.x));
      expect(dumpTruck.position.y, GameConstants.groundSurfaceY);
      expect(telehandler.position.y, GameConstants.groundSurfaceY);
      expect(backhoe.position.y, GameConstants.groundSurfaceY);
      expect(heavyHaul.position.y, GameConstants.groundSurfaceY);
      expect(crane.position.y, GameConstants.groundSurfaceY);
    });

    test('Driving calibrated vehicles rotates wheels proportionally without losing ground contact', () {
      final dtTruck = DumpTruckComponent(position: Vector2(500.0, GameConstants.groundSurfaceY));
      dtTruck.isDrivingForward = true;
      dtTruck.update(0.8);
      expect(dtTruck.position.x, greaterThan(500.0));
      expect(dtTruck.position.y, GameConstants.groundSurfaceY);
      expect(dtTruck.wheelAngleRad, greaterThan(0.0));

      final th = TelehandlerComponent(position: Vector2(500.0, GameConstants.groundSurfaceY));
      th.isDrivingReverse = true;
      th.update(0.8);
      expect(th.position.x, lessThan(500.0));
      expect(th.position.y, GameConstants.groundSurfaceY);
      expect(th.wheelAngleRad, lessThan(0.0));

      final bh = BackhoeLoaderComponent(position: Vector2(500.0, GameConstants.groundSurfaceY));
      bh.input.moveForward = true;
      bh.update(0.8);
      expect(bh.position.x, greaterThan(500.0));
      expect(bh.position.y, GameConstants.groundSurfaceY);
      expect(bh.wheelAngleRad, greaterThan(0.0));

      final hh = HeavyHaulComponent(position: Vector2(500.0, GameConstants.groundSurfaceY));
      hh.input.moveForward = true;
      hh.update(0.8);
      expect(hh.position.x, greaterThan(500.0));
      expect(hh.position.y, GameConstants.groundSurfaceY);
      expect(hh.truckWheelAngleRad, greaterThan(0.0));
      expect(hh.trailerWheelAngleRad, greaterThan(hh.truckWheelAngleRad));

      final mc = MobileCraneComponent(position: Vector2(500.0, GameConstants.groundSurfaceY));
      mc.input.moveForward = true;
      mc.update(0.8);
      expect(mc.position.x, greaterThan(500.0));
      expect(mc.position.y, GameConstants.groundSurfaceY);
      expect(mc.wheelAngleRad, greaterThan(0.0));
    });

    test('Calibrated articulation pivots & world tip helpers match physical extents', () {
      final dt = DumpTruckComponent(position: Vector2(1000.0, GameConstants.groundSurfaceY));
      final discharge = dt.computeRearDischargeWorld();
      expect(discharge.x, closeTo(835.0, 1e-3));
      expect(discharge.y, closeTo(GameConstants.groundSurfaceY - 45.0, 1e-3));

      final hh = HeavyHaulComponent(position: Vector2(1200.0, GameConstants.groundSurfaceY));
      final deck = hh.computeLowboyDeckWorld();
      expect(deck.x, lessThan(hh.position.x - 200.0));
      expect(deck.y.isFinite, isTrue);

      final th = TelehandlerComponent(position: Vector2(950.0, GameConstants.groundSurfaceY));
      final tip0 = th.computeForkTipWorld();
      th.restoreKinematicState(pitchRad: 0.4, extensionRatio: 1.0, tiltRad: 0.1);
      final tip1 = th.computeForkTipWorld();
      expect(tip1.x, greaterThan(tip0.x));
      expect(tip1.y, lessThan(tip0.y));

      final bh = BackhoeLoaderComponent(position: Vector2(1000.0, GameConstants.groundSurfaceY));
      final rearTip = bh.computeRearBucketTipWorld();
      final frontTip = bh.computeFrontBucketTipWorld();
      expect(rearTip.x, lessThan(bh.position.x));
      expect(frontTip.x, greaterThan(bh.position.x));
    });
  });
}
