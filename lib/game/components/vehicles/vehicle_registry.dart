import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../../core/constants/game_constants.dart';
import 'vehicle_type.dart';

/// Immutable catalog metadata for one construction vehicle in the fleet.
class VehicleDefinition {
  const VehicleDefinition({
    required this.vehicleId,
    required this.type,
    required this.displayName,
    required this.category,
    required this.description,
    this.isCampaignEnabled = true,
    this.ownedByDefault = true,
    this.defaultSpawnX = GameConstants.defaultExcavatorX,
  });

  /// Stable string identifier that never changes across sessions or refactors.
  final String vehicleId;
  final VehicleType type;
  final String displayName;
  final String category;
  final String description;

  /// True for verified vehicles active in the Stage 18 campaign expansion.
  final bool isCampaignEnabled;
  final bool ownedByDefault;
  final double defaultSpawnX;
}

/// Global immutable vehicle catalog separating stable IDs from mutable gameplay state.
///
/// Selecting or switching a vehicle in the garage or in a mission never deletes,
/// mutates, or unregisters any [VehicleDefinition] from this registry.
class VehicleRegistry {
  VehicleRegistry._();

  static const String idExcavator = 'excavator';
  static const String idDumpTruck = 'dump_truck';
  static const String idTelehandler = 'telehandler';
  static const String idBackhoeLoader = 'backhoe_loader';
  static const String idHeavyHaul = 'heavy_haul';
  static const String idMobileCrane = 'mobile_crane';
  static const String idCementMixer = 'cement_mixer';

  static const List<VehicleDefinition> catalog = <VehicleDefinition>[
    VehicleDefinition(
      vehicleId: idExcavator,
      type: VehicleType.excavator,
      displayName: 'Hydraulic Excavator',
      category: 'Excavation & Demolition',
      description:
          'Tracked heavy excavator supporting deep trench digging, hydraulic breaker demolition, and grapple material handling.',
      isCampaignEnabled: true,
    ),
    VehicleDefinition(
      vehicleId: idDumpTruck,
      type: VehicleType.dumpTruck,
      displayName: 'Articulated Dump Truck',
      category: 'Earthworks & Material Hauling',
      description:
          'Heavy-duty 3-axle rear-dump haul truck with hydraulic hoist tipping bed and gravity tailgate.',
      isCampaignEnabled: true,
    ),
    VehicleDefinition(
      vehicleId: idTelehandler,
      type: VehicleType.telehandler,
      displayName: 'Telescopic Handler',
      category: 'High-Reach Material Handling',
      description:
          '4WD telescoping boom forklift with self-leveling fork carriage and stabilizing front outriggers.',
      isCampaignEnabled: true,
    ),
    VehicleDefinition(
      vehicleId: idBackhoeLoader,
      type: VehicleType.backhoeLoader,
      displayName: 'Backhoe Loader',
      category: 'Dual Utility Excavation',
      description:
          'Combination front-bucket loader and rear excavator (paused from active expansion scope).',
      isCampaignEnabled: false,
    ),
    VehicleDefinition(
      vehicleId: idHeavyHaul,
      type: VehicleType.heavyHaul,
      displayName: 'Heavy Haul & Lowboy',
      category: 'Heavy Equipment Transport',
      description:
          'Articulated fifth-wheel tractor and tri-axle lowboy trailer with hydraulic ramps and cargo tie-down interlocks.',
      isCampaignEnabled: true,
    ),
    VehicleDefinition(
      vehicleId: idMobileCrane,
      type: VehicleType.mobileCrane,
      displayName: 'Mobile All-Terrain Crane',
      category: 'Heavy Lifting & Structural Erection',
      description:
          '5-axle all-terrain crane with outriggers, slewing superstructure, telescopic boom, and wire-rope hook hoist.',
      isCampaignEnabled: true,
    ),
    VehicleDefinition(
      vehicleId: idCementMixer,
      type: VehicleType.cementMixer,
      displayName: 'Cement Mixer Truck',
      category: 'Concrete Delivery',
      description:
          'Rotating-drum concrete mixer truck with articulated discharge chute (paused from active expansion scope).',
      isCampaignEnabled: false,
    ),
  ];

  static final Map<String, VehicleDefinition> _byId =
      UnmodifiableMapView<String, VehicleDefinition>({
    for (final def in catalog) def.vehicleId: def,
  });

  static final Map<VehicleType, VehicleDefinition> _byType =
      UnmodifiableMapView<VehicleType, VehicleDefinition>({
    for (final def in catalog) def.type: def,
  });

  static String idForType(VehicleType type) =>
      _byType[type]?.vehicleId ?? idExcavator;

  static VehicleDefinition definitionForType(VehicleType type) =>
      _byType[type]!;

  static VehicleDefinition? findById(String vehicleId) => _byId[vehicleId];

  static VehicleType? typeForId(String vehicleId) => _byId[vehicleId]?.type;

  static bool containsId(String vehicleId) => _byId.containsKey(vehicleId);

  static List<VehicleDefinition> get allDefinitions => catalog;

  static List<VehicleDefinition> get activeCampaignVehicles => catalog
      .where((v) => v.isCampaignEnabled)
      .toList(growable: false);
}

/// Persistent per-vehicle ownership, unlock, and upgrade record stored in the garage.
class GarageVehicleRecord {
  const GarageVehicleRecord({
    required this.vehicleId,
    required this.owned,
    required this.unlocked,
    this.engineLevel = 1,
    this.hydraulicsLevel = 1,
    this.capacityLevel = 1,
  }) : assert(engineLevel >= 1),
       assert(hydraulicsLevel >= 1),
       assert(capacityLevel >= 1);

  factory GarageVehicleRecord.initial(VehicleDefinition def) =>
      GarageVehicleRecord(
        vehicleId: def.vehicleId,
        owned: def.ownedByDefault,
        unlocked: true,
      );

  final String vehicleId;
  final bool owned;
  final bool unlocked;
  final int engineLevel;
  final int hydraulicsLevel;
  final int capacityLevel;

  GarageVehicleRecord copyWith({
    bool? owned,
    bool? unlocked,
    int? engineLevel,
    int? hydraulicsLevel,
    int? capacityLevel,
  }) {
    return GarageVehicleRecord(
      vehicleId: vehicleId,
      owned: owned ?? this.owned,
      unlocked: unlocked ?? this.unlocked,
      engineLevel: engineLevel ?? this.engineLevel,
      hydraulicsLevel: hydraulicsLevel ?? this.hydraulicsLevel,
      capacityLevel: capacityLevel ?? this.capacityLevel,
    );
  }

  Map<String, dynamic> toJsonMap() => {
    'vehicle_id': vehicleId,
    'owned': owned,
    'unlocked': unlocked,
    'engine_level': engineLevel,
    'hydraulics_level': hydraulicsLevel,
    'capacity_level': capacityLevel,
  };

  static GarageVehicleRecord fromJsonMap(Map<String, dynamic> map) {
    final id = map['vehicle_id'];
    if (id is! String || !VehicleRegistry.containsId(id)) {
      throw FormatException('Invalid garage vehicle_id: $id');
    }
    return GarageVehicleRecord(
      vehicleId: id,
      owned: map['owned'] as bool? ?? true,
      unlocked: map['unlocked'] as bool? ?? true,
      engineLevel: ((map['engine_level'] as num?)?.toInt() ?? 1).clamp(1, 5),
      hydraulicsLevel:
          ((map['hydraulics_level'] as num?)?.toInt() ?? 1).clamp(1, 5),
      capacityLevel:
          ((map['capacity_level'] as num?)?.toInt() ?? 1).clamp(1, 5),
    );
  }
}

/// Manages garage showcase selection, vehicle ownership, and persistent upgrades.
///
/// Strictly separated from [MissionConfig.resolvedAssignedVehicle] and runtime
/// active vehicle control in [VehicleManager]: switching a vehicle in the garage
/// never removes other vehicles, never erases upgrades/state, and never alters
/// which primary vehicle a campaign mission spawns.
class GarageStateController {
  GarageStateController({
    String initialSelectedVehicleId = VehicleRegistry.idExcavator,
  }) : _selectedVehicleId = VehicleRegistry.containsId(initialSelectedVehicleId)
           ? initialSelectedVehicleId
           : VehicleRegistry.idExcavator {
    _initDefaults();
    selectedVehicleIdNotifier = ValueNotifier<String>(_selectedVehicleId);
  }

  final Map<String, GarageVehicleRecord> _records =
      <String, GarageVehicleRecord>{};
  String _selectedVehicleId;
  bool _dirty = false;

  late final ValueNotifier<String> selectedVehicleIdNotifier;

  String get selectedVehicleId => _selectedVehicleId;
  VehicleType get selectedVehicleType =>
      VehicleRegistry.typeForId(_selectedVehicleId) ?? VehicleType.excavator;
  bool get isDirty => _dirty;

  List<GarageVehicleRecord> get allRecords => List<GarageVehicleRecord>.unmodifiable([
    for (final def in VehicleRegistry.catalog)
      _records[def.vehicleId] ?? GarageVehicleRecord.initial(def),
  ]);

  void _initDefaults() {
    _records.clear();
    for (final def in VehicleRegistry.catalog) {
      _records[def.vehicleId] = GarageVehicleRecord.initial(def);
    }
  }

  GarageVehicleRecord recordFor(String vehicleId) {
    final existing = _records[vehicleId];
    if (existing != null) return existing;
    final def = VehicleRegistry.findById(vehicleId);
    if (def != null) {
      final created = GarageVehicleRecord.initial(def);
      _records[vehicleId] = created;
      return created;
    }
    throw ArgumentError.value(vehicleId, 'vehicleId', 'Unknown vehicle ID');
  }

  GarageVehicleRecord recordForType(VehicleType type) =>
      recordFor(VehicleRegistry.idForType(type));

  /// Selects a vehicle for garage inspection/showcase without touching other
  /// vehicles, saved upgrades, or active campaign mission assignments.
  bool selectGarageVehicle(String vehicleId) {
    if (!VehicleRegistry.containsId(vehicleId)) return false;
    final rec = recordFor(vehicleId);
    if (!rec.unlocked || !rec.owned) return false;
    if (_selectedVehicleId != vehicleId) {
      _selectedVehicleId = vehicleId;
      selectedVehicleIdNotifier.value = vehicleId;
      _dirty = true;
    }
    return true;
  }

  bool selectGarageVehicleType(VehicleType type) =>
      selectGarageVehicle(VehicleRegistry.idForType(type));

  bool setVehicleUpgrade(
    String vehicleId, {
    int? engineLevel,
    int? hydraulicsLevel,
    int? capacityLevel,
  }) {
    if (!VehicleRegistry.containsId(vehicleId)) return false;
    final prev = recordFor(vehicleId);
    _records[vehicleId] = prev.copyWith(
      engineLevel: engineLevel?.clamp(1, 5),
      hydraulicsLevel: hydraulicsLevel?.clamp(1, 5),
      capacityLevel: capacityLevel?.clamp(1, 5),
    );
    _dirty = true;
    return true;
  }

  void clearDirtyFlag() {
    _dirty = false;
  }

  void resetToDefaults() {
    _initDefaults();
    _selectedVehicleId = VehicleRegistry.idExcavator;
    selectedVehicleIdNotifier.value = _selectedVehicleId;
    _dirty = false;
  }

  Map<String, dynamic> toJsonMap() => {
    'selected_vehicle_id': _selectedVehicleId,
    'records': {
      for (final def in VehicleRegistry.catalog)
        def.vehicleId: recordFor(def.vehicleId).toJsonMap(),
    },
  };

  void restoreFromJsonMap(Map<String, dynamic>? raw) {
    _initDefaults();
    if (raw == null) {
      _selectedVehicleId = VehicleRegistry.idExcavator;
      selectedVehicleIdNotifier.value = _selectedVehicleId;
      _dirty = false;
      return;
    }
    final rawRecords = raw['records'];
    if (rawRecords is Map<String, dynamic>) {
      for (final entry in rawRecords.entries) {
        final v = entry.value;
        if (v is Map<String, dynamic> &&
            VehicleRegistry.containsId(entry.key)) {
          try {
            _records[entry.key] = GarageVehicleRecord.fromJsonMap(v);
          } catch (_) {}
        }
      }
    }
    final rawSelected = raw['selected_vehicle_id'];
    if (rawSelected is String && VehicleRegistry.containsId(rawSelected)) {
      _selectedVehicleId = rawSelected;
    } else {
      _selectedVehicleId = VehicleRegistry.idExcavator;
    }
    selectedVehicleIdNotifier.value = _selectedVehicleId;
    _dirty = false;
  }

  void dispose() {
    selectedVehicleIdNotifier.dispose();
  }
}
