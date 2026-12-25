import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 17.9 — Cement Mixer Gameplay, Controls & Cargo Unloading', () {
    test('start, stop, mix, speed cycle, and reverse unloading controls work coherently', () {
      final truck = CementMixerComponent();
      expect(truck.drumState, CementMixerDrumState.stopped);

      truck.startDrum();
      expect(truck.drumState, CementMixerDrumState.mixing);

      truck.cycleDrumSpeed();
      expect(truck.drumState, CementMixerDrumState.fast);

      truck.cycleDrumSpeed();
      expect(truck.drumState, CementMixerDrumState.slow);

      truck.stopDrum();
      expect(truck.drumState, CementMixerDrumState.stopped);

      // Invalid unloading prevented when position checker rejects
      truck.canUnloadChecker = (x) => x >= 1000.0;
      expect(truck.beginUnloading(), isFalse);
      expect(truck.drumState, CementMixerDrumState.stopped);

      // Drive to valid unloading zone and unload
      truck.input.driveForward = true;
      for (int i = 0; i < 200; i++) {
        truck.update(0.05);
      }
      truck.input.releaseAll();
      expect(truck.position.x, greaterThanOrEqualTo(1000.0));
      expect(truck.beginUnloading(), isTrue);
      expect(truck.drumState, CementMixerDrumState.reverseUnloading);

      final startVol = truck.concreteVolume;
      for (int i = 0; i < 30; i++) {
        truck.update(0.05);
      }
      expect(truck.concreteVolume, lessThan(startVol));
      expect(truck.totalDeliveredVolume, closeTo(startVol - truck.concreteVolume, 1e-4));
      expect(truck.chuteDeployRatio, greaterThan(0.5));

      // Drain remaining concrete and verify exactly-once transaction & auto-stop
      for (int i = 0; i < 400; i++) {
        truck.update(0.05);
      }
      expect(truck.concreteVolume, 0.0);
      expect(truck.drumState, CementMixerDrumState.stopped);
      expect(truck.drumController.completedDeliveryTransactions, 1);
      expect(truck.beginUnloading(), isFalse);
    });

    test('VehicleManager selects CementMixer without altering other vehicles', () {
      final exc = ExcavatorComponent();
      final dump = DumpTruckComponent();
      final cmx = CementMixerComponent();
      final vm = VehicleManager(
        excavator: exc,
        dumpTruck: dump,
        cementMixer: cmx,
      );
      vm.selectVehicle(VehicleType.cementMixer);
      expect(vm.isCementMixerActive, isTrue);
      expect(cmx.isVisible, isTrue);
      expect(exc.isVisible, isFalse);
      expect(dump.isVisible, isFalse);
    });
  });
}
