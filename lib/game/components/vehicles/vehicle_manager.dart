import 'package:flame/components.dart';
import '../excavator/excavator_component.dart';
import 'dump_truck/dump_truck_component.dart';
import 'vehicle_type.dart';

/// Controller managing active vehicle selection, input routing, camera targeting,
/// and vehicle state preservation across switching transitions.
class VehicleManager {
  VehicleManager({
    required this.excavator,
    required this.dumpTruck,
    VehicleType activeVehicleType = VehicleType.excavator,
  }) : _activeVehicleType = activeVehicleType;

  final ExcavatorComponent excavator;
  final DumpTruckComponent dumpTruck;

  VehicleType _activeVehicleType;

  VehicleType get activeVehicleType => _activeVehicleType;
  bool get isExcavatorActive => _activeVehicleType == VehicleType.excavator;
  bool get isDumpTruckActive => _activeVehicleType == VehicleType.dumpTruck;

  PositionComponent get activeVehicleComponent =>
      isExcavatorActive ? excavator : dumpTruck;

  double get activeVehicleWorldX => activeVehicleComponent.position.x;

  /// Switches active controlled vehicle and releases all held inputs.
  void selectVehicle(VehicleType type) {
    if (_activeVehicleType == type) return;

    // Release inputs on active vehicle before switching
    excavator.operatorInput.resetAll();
    dumpTruck.releaseInputs();

    _activeVehicleType = type;
  }

  /// Toggles between Excavator and Dump Truck.
  VehicleType toggleVehicle() {
    final nextType = isExcavatorActive ? VehicleType.dumpTruck : VehicleType.excavator;
    selectVehicle(nextType);
    return _activeVehicleType;
  }
}
