import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';
import '../excavator/excavator_component.dart';
import 'backhoe_loader/backhoe_loader_component.dart';
import 'cement_mixer/cement_mixer_component.dart';
import 'dump_truck/dump_truck_component.dart';
import 'heavy_haul/heavy_haul_component.dart';
import 'mobile_crane/mobile_crane_component.dart';
import 'telehandler/telehandler_component.dart';
import 'vehicle_type.dart';

/// Controller managing active vehicle selection, input routing, camera targeting,
/// and vehicle state preservation across switching transitions across Excavator, Dump Truck, Telehandler, Backhoe Loader, Heavy Haul, and Mobile Crane.
class VehicleManager {
  VehicleManager({
    required this.excavator,
    required this.dumpTruck,
    this.telehandler,
    this.backhoeLoader,
    this.heavyHaul,
    this.mobileCrane,
    this.cementMixer,
    VehicleType activeVehicleType = VehicleType.excavator,
  })  : _activeVehicleType = activeVehicleType,
        activeVehicleNotifier = ValueNotifier<VehicleType>(activeVehicleType);

  ExcavatorComponent excavator;
  final DumpTruckComponent dumpTruck;
  final TelehandlerComponent? telehandler;
  final BackhoeLoaderComponent? backhoeLoader;
  final HeavyHaulComponent? heavyHaul;
  final MobileCraneComponent? mobileCrane;
  final CementMixerComponent? cementMixer;

  final ValueNotifier<VehicleType> activeVehicleNotifier;
  VehicleType _activeVehicleType;

  VehicleType get activeVehicleType => _activeVehicleType;
  bool get isExcavatorActive => _activeVehicleType == VehicleType.excavator;
  bool get isDumpTruckActive => _activeVehicleType == VehicleType.dumpTruck;
  bool get isTelehandlerActive => _activeVehicleType == VehicleType.telehandler;
  bool get isBackhoeLoaderActive => _activeVehicleType == VehicleType.backhoeLoader;
  bool get isHeavyHaulActive => _activeVehicleType == VehicleType.heavyHaul;
  bool get isMobileCraneActive => _activeVehicleType == VehicleType.mobileCrane;
  bool get isCementMixerActive => _activeVehicleType == VehicleType.cementMixer;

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
      case VehicleType.mobileCrane:
        return mobileCrane ?? excavator;
      case VehicleType.cementMixer:
        return cementMixer ?? excavator;
    }
  }

  double get activeVehicleWorldX => activeVehicleComponent.position.x;

  /// Rebinds [excavator] when rebuilt during config changes while preserving active visibility.
  void rebindExcavator(ExcavatorComponent updated) {
    excavator = updated;
    _updateVisibilities();
  }

  /// Releases all held inputs and stops locomotion across every fleet vehicle.
  void releaseAllInputs() {
    excavator.stopMovementAndClearInput();
    dumpTruck.releaseInputs();
    telehandler?.releaseInputs();
    backhoeLoader?.input.releaseAll();
    heavyHaul?.input.releaseAll();
    mobileCrane?.input.releaseAll();
    cementMixer?.input.releaseAll();
  }

  /// Resolves a [VehicleType] from persisted string name safely.
  static VehicleType parseVehicleType(String? rawName) {
    if (rawName == null || rawName.isEmpty) return VehicleType.excavator;
    for (final v in VehicleType.values) {
      if (v.name == rawName) return v;
    }
    return VehicleType.excavator;
  }

  /// Switches active controlled vehicle and releases all held inputs.
  void selectVehicle(VehicleType type, {double? worldX, double? groundY}) {
    releaseAllInputs();

    _activeVehicleType = type;
    activeVehicleNotifier.value = type;

    _updateVisibilities();

    if (worldX != null && groundY != null) {
      activeVehicleComponent.position.x = worldX;
      activeVehicleComponent.position.y = groundY;
    }
  }

  /// Updates Flame component visibility so only the active vehicle is rendered.
  void _updateVisibilities() {
    excavator.isVisible = (_activeVehicleType == VehicleType.excavator);
    dumpTruck.isVisible = (_activeVehicleType == VehicleType.dumpTruck);
    if (telehandler != null) telehandler!.isVisible = (_activeVehicleType == VehicleType.telehandler);
    if (backhoeLoader != null) backhoeLoader!.isVisible = (_activeVehicleType == VehicleType.backhoeLoader);
    if (heavyHaul != null) heavyHaul!.isVisible = (_activeVehicleType == VehicleType.heavyHaul);
    if (mobileCrane != null) mobileCrane!.isVisible = (_activeVehicleType == VehicleType.mobileCrane);
    if (cementMixer != null) cementMixer!.isVisible = (_activeVehicleType == VehicleType.cementMixer);
  }

  /// Cycles between Excavator -> Dump Truck -> Telehandler -> Backhoe Loader -> Heavy Haul -> Mobile Crane -> Excavator.
  VehicleType toggleVehicle({bool repositionToActive = false}) {
    final currentX = activeVehicleWorldX;
    final currentY = activeVehicleComponent.position.y;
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
        nextType = mobileCrane != null ? VehicleType.mobileCrane : VehicleType.excavator;
      case VehicleType.mobileCrane:
        nextType = cementMixer != null ? VehicleType.cementMixer : VehicleType.excavator;
      case VehicleType.cementMixer:
        nextType = VehicleType.excavator;
    }
    selectVehicle(
      nextType,
      worldX: repositionToActive ? currentX : null,
      groundY: repositionToActive ? currentY : null,
    );
    return _activeVehicleType;
  }
}
