import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';

import '../excavator/excavator_component.dart';
import 'backhoe_loader/backhoe_loader_component.dart';
import 'cement_mixer/cement_mixer_component.dart';
import 'dump_truck/dump_truck_component.dart';
import 'heavy_haul/heavy_haul_component.dart';
import 'mobile_crane/mobile_crane_component.dart';
import 'telehandler/telehandler_component.dart';
import 'vehicle_registry.dart';
import 'vehicle_type.dart';

/// Controller managing the active playable vehicle instance, mission-scoped
/// multi-vehicle visibility (e.g., Level 4 companion excavator + dump truck),
/// input isolation, and state preservation across vehicle & mission switches.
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
    Set<VehicleType>? visibleVehicles,
  }) : _activeVehicleType = activeVehicleType,
       _visibleVehicles = Set<VehicleType>.from(
         visibleVehicles ?? <VehicleType>{activeVehicleType},
       ),
       activeVehicleNotifier = ValueNotifier<VehicleType>(activeVehicleType),
       visibleVehiclesNotifier = ValueNotifier<Set<VehicleType>>(
         Set<VehicleType>.unmodifiable(
           visibleVehicles ?? <VehicleType>{activeVehicleType},
         ),
       ) {
    _updateVisibilities();
  }

  ExcavatorComponent excavator;
  final DumpTruckComponent dumpTruck;
  final TelehandlerComponent? telehandler;
  final BackhoeLoaderComponent? backhoeLoader;
  final HeavyHaulComponent? heavyHaul;
  final MobileCraneComponent? mobileCrane;
  final CementMixerComponent? cementMixer;

  final ValueNotifier<VehicleType> activeVehicleNotifier;
  final ValueNotifier<Set<VehicleType>> visibleVehiclesNotifier;
  VehicleType _activeVehicleType;
  final Set<VehicleType> _visibleVehicles;

  VehicleType get activeVehicleType => _activeVehicleType;
  String get activeVehicleId => VehicleRegistry.idForType(_activeVehicleType);
  Set<VehicleType> get sceneVisibleVehicles =>
      Set<VehicleType>.unmodifiable(_visibleVehicles);

  bool get isExcavatorActive => _activeVehicleType == VehicleType.excavator;
  bool get isDumpTruckActive => _activeVehicleType == VehicleType.dumpTruck;
  bool get isTelehandlerActive => _activeVehicleType == VehicleType.telehandler;
  bool get isBackhoeLoaderActive =>
      _activeVehicleType == VehicleType.backhoeLoader;
  bool get isHeavyHaulActive => _activeVehicleType == VehicleType.heavyHaul;
  bool get isMobileCraneActive => _activeVehicleType == VehicleType.mobileCrane;
  bool get isCementMixerActive => _activeVehicleType == VehicleType.cementMixer;

  /// Returns whether [type] has an instantiated component in this manager.
  bool hasComponent(VehicleType type) => componentOrNullFor(type) != null;

  /// Returns the concrete component for [type], or `null` if unavailable.
  PositionComponent? componentOrNullFor(VehicleType type) {
    switch (type) {
      case VehicleType.excavator:
        return excavator;
      case VehicleType.dumpTruck:
        return dumpTruck;
      case VehicleType.telehandler:
        return telehandler;
      case VehicleType.backhoeLoader:
        return backhoeLoader;
      case VehicleType.heavyHaul:
        return heavyHaul;
      case VehicleType.mobileCrane:
        return mobileCrane;
      case VehicleType.cementMixer:
        return cementMixer;
    }
  }

  /// Returns the active controlled Flame component (falls back safely to excavator).
  PositionComponent get activeVehicleComponent =>
      componentOrNullFor(_activeVehicleType) ?? excavator;

  double get activeVehicleWorldX => activeVehicleComponent.position.x;

  /// Returns the live horizontal linear velocity (`px/s`) of the active vehicle.
  double get activeVehicleVelocityX {
    switch (_activeVehicleType) {
      case VehicleType.excavator:
        return excavator.currentVelocityX;
      case VehicleType.dumpTruck:
        return dumpTruck.linearVelocity;
      case VehicleType.telehandler:
        return telehandler?.linearVelocity ?? 0.0;
      case VehicleType.heavyHaul:
        return heavyHaul?.linearVelocity ?? 0.0;
      case VehicleType.mobileCrane:
        return mobileCrane?.linearVelocity ?? 0.0;
      case VehicleType.backhoeLoader:
      case VehicleType.cementMixer:
        return 0.0;
    }
  }

  /// Returns whether [type] is currently marked visible in the active scene.
  bool isVehicleVisible(VehicleType type) => _visibleVehicles.contains(type);

  /// Updates which fleet vehicles remain visible simultaneously without
  /// destroying or mutating any unselected vehicle's stored state.
  void setVisibleVehicles(Set<VehicleType> visible) {
    _visibleVehicles
      ..clear()
      ..addAll(visible)
      ..add(_activeVehicleType);
    _updateVisibilities();
    visibleVehiclesNotifier.value = Set<VehicleType>.unmodifiable(
      _visibleVehicles,
    );
  }

  /// Rebinds [excavator] when rebuilt during config changes while preserving visibility.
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

  /// Resolves a [VehicleType] from persisted string name or stable vehicle ID safely.
  static VehicleType parseVehicleType(String? rawName) {
    if (rawName == null || rawName.isEmpty) return VehicleType.excavator;
    for (final v in VehicleType.values) {
      if (v.name == rawName) return v;
    }
    return VehicleRegistry.typeForId(rawName) ?? VehicleType.excavator;
  }

  /// Switches the active controlled vehicle without erasing other vehicles'
  /// state or hiding declared co-present scene companions.
  ///
  /// When [visibleVehicles] is omitted: if [type] is already one of the current
  /// scene-visible vehicles (e.g., switching between companion Excavator and
  /// primary Dump Truck in Level 4), existing companions remain visible so no
  /// vehicle disappears unexpectedly. Otherwise visibility scopes cleanly to
  /// `{type}`.
  void selectVehicle(
    VehicleType type, {
    double? worldX,
    double? groundY,
    Set<VehicleType>? visibleVehicles,
  }) {
    releaseAllInputs();

    _activeVehicleType = type;
    if (visibleVehicles != null) {
      _visibleVehicles
        ..clear()
        ..addAll(visibleVehicles)
        ..add(type);
    } else if (!_visibleVehicles.contains(type)) {
      _visibleVehicles
        ..clear()
        ..add(type);
    }

    _updateVisibilities();

    if (worldX != null) {
      activeVehicleComponent.position.x = worldX;
    }
    if (groundY != null) {
      activeVehicleComponent.position.y = groundY;
    }

    activeVehicleNotifier.value = type;
    visibleVehiclesNotifier.value = Set<VehicleType>.unmodifiable(
      _visibleVehicles,
    );
  }

  /// Updates Flame component visibility strictly from [_visibleVehicles].
  void _updateVisibilities() {
    excavator.isVisible = _visibleVehicles.contains(VehicleType.excavator);
    dumpTruck.isVisible = _visibleVehicles.contains(VehicleType.dumpTruck);
    if (telehandler != null) {
      telehandler!.isVisible = _visibleVehicles.contains(
        VehicleType.telehandler,
      );
    }
    if (backhoeLoader != null) {
      backhoeLoader!.isVisible = _visibleVehicles.contains(
        VehicleType.backhoeLoader,
      );
    }
    if (heavyHaul != null) {
      heavyHaul!.isVisible = _visibleVehicles.contains(VehicleType.heavyHaul);
    }
    if (mobileCrane != null) {
      mobileCrane!.isVisible = _visibleVehicles.contains(
        VehicleType.mobileCrane,
      );
    }
    if (cementMixer != null) {
      cementMixer!.isVisible = _visibleVehicles.contains(
        VehicleType.cementMixer,
      );
    }
  }

  /// Cycles through available fleet vehicles (used only in Developer Debug Mode).
  VehicleType toggleVehicle({bool repositionToActive = false}) {
    final currentX = activeVehicleWorldX;
    final currentY = activeVehicleComponent.position.y;
    final VehicleType nextType;
    switch (_activeVehicleType) {
      case VehicleType.excavator:
        nextType = VehicleType.dumpTruck;
      case VehicleType.dumpTruck:
        nextType = telehandler != null
            ? VehicleType.telehandler
            : VehicleType.excavator;
      case VehicleType.telehandler:
        nextType = backhoeLoader != null
            ? VehicleType.backhoeLoader
            : VehicleType.excavator;
      case VehicleType.backhoeLoader:
        nextType = heavyHaul != null
            ? VehicleType.heavyHaul
            : VehicleType.excavator;
      case VehicleType.heavyHaul:
        nextType = mobileCrane != null
            ? VehicleType.mobileCrane
            : VehicleType.excavator;
      case VehicleType.mobileCrane:
        nextType = cementMixer != null
            ? VehicleType.cementMixer
            : VehicleType.excavator;
      case VehicleType.cementMixer:
        nextType = VehicleType.excavator;
    }
    selectVehicle(
      nextType,
      worldX: repositionToActive ? currentX : null,
      groundY: repositionToActive ? currentY : null,
      visibleVehicles: {nextType},
    );
    return _activeVehicleType;
  }

  void dispose() {
    activeVehicleNotifier.dispose();
    visibleVehiclesNotifier.dispose();
  }
}
