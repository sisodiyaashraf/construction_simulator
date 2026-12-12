import 'package:flame/components.dart';
import '../excavator/excavator_component.dart';
import 'backhoe_loader/backhoe_loader_component.dart';
import 'dump_truck/dump_truck_component.dart';
import 'heavy_haul/heavy_haul_component.dart';
import 'telehandler/telehandler_component.dart';
import 'vehicle_type.dart';

/// Controller managing active vehicle selection, input routing, camera targeting,
/// and vehicle state preservation across switching transitions across Excavator, Dump Truck, Telehandler, Backhoe Loader, and Heavy Haul.
class VehicleManager {
  VehicleManager({
    required this.excavator,
    required this.dumpTruck,
    this.telehandler,
    this.backhoeLoader,
    this.heavyHaul,
    VehicleType activeVehicleType = VehicleType.excavator,
  }) : _activeVehicleType = activeVehicleType;

  final ExcavatorComponent excavator;
  final DumpTruckComponent dumpTruck;
  final TelehandlerComponent? telehandler;
  final BackhoeLoaderComponent? backhoeLoader;
  final HeavyHaulComponent? heavyHaul;

  VehicleType _activeVehicleType;

  VehicleType get activeVehicleType => _activeVehicleType;
  bool get isExcavatorActive => _activeVehicleType == VehicleType.excavator;
  bool get isDumpTruckActive => _activeVehicleType == VehicleType.dumpTruck;
  bool get isTelehandlerActive => _activeVehicleType == VehicleType.telehandler;
  bool get isBackhoeLoaderActive => _activeVehicleType == VehicleType.backhoeLoader;
  bool get isHeavyHaulActive => _activeVehicleType == VehicleType.heavyHaul;

  PositionComponent get activeVehicleComponent {
    switch (_activeVehicleType) {
      case VehicleType.excavator:
        return excavator;
      case VehicleType.dumpTruck:
        return dumpTruck;
      case VehicleType.telehandler:
        return telehandler ?? excavator;
      case VehicleType.backhoeLoader:
        return backhoeLoader ?? excavator;
      case VehicleType.heavyHaul:
        return heavyHaul ?? excavator;
    }
  }

  double get activeVehicleWorldX => activeVehicleComponent.position.x;

  /// Switches active controlled vehicle and releases all held inputs.
  void selectVehicle(VehicleType type) {
    if (_activeVehicleType == type) return;

    // Release inputs on all vehicles before switching
    excavator.operatorInput.resetAll();
    dumpTruck.releaseInputs();
    telehandler?.releaseInputs();
    backhoeLoader?.input.releaseAll();
    heavyHaul?.input.releaseAll();

    _activeVehicleType = type;
  }

  /// Cycles between Excavator -> Dump Truck -> Telehandler -> Backhoe Loader -> Heavy Haul -> Excavator.
  VehicleType toggleVehicle() {
    final VehicleType nextType;
    switch (_activeVehicleType) {
      case VehicleType.excavator:
        nextType = VehicleType.dumpTruck;
      case VehicleType.dumpTruck:
        nextType = telehandler != null ? VehicleType.telehandler : VehicleType.excavator;
      case VehicleType.telehandler:
        nextType = backhoeLoader != null ? VehicleType.backhoeLoader : VehicleType.excavator;
      case VehicleType.backhoeLoader:
        nextType = heavyHaul != null ? VehicleType.heavyHaul : VehicleType.excavator;
      case VehicleType.heavyHaul:
        nextType = VehicleType.excavator;
    }
    selectVehicle(nextType);
    return _activeVehicleType;
  }
}
