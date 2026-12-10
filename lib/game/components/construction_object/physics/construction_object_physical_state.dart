import '../materials/construction_material_type.dart';
import 'object_lifecycle_state.dart';
import 'object_physical_interaction_state.dart';
import 'object_weight_category.dart';

/// Immutable physical state snapshot for an interactive construction object.
class ConstructionObjectPhysicalState {
  const ConstructionObjectPhysicalState({
    required this.id,
    required this.type,
    required this.worldX,
    required this.groundY,
    required this.width,
    required this.height,
    this.rotationRad = 0.0,
    this.materialType = ConstructionMaterialType.concrete,
    this.weightCategory = ObjectWeightCategory.medium,
    this.interactionState = ObjectPhysicalInteractionState.idle,
    this.lifecycleState = ObjectLifecycleState.available,
    this.isTargetable = true,
    this.isMovable = true,
    this.isBreakable = true,
    this.isGrippable = true,
    this.currentHp = 3,
    this.maxHp = 3,
    this.prerequisiteIds = const <String>[],
  });

  final String id;
  final String type;
  final double worldX;
  final double groundY;
  final double width;
  final double height;
  final double rotationRad;
  final ConstructionMaterialType materialType;
  final ObjectWeightCategory weightCategory;
  final ObjectPhysicalInteractionState interactionState;
  final ObjectLifecycleState lifecycleState;
  final bool isTargetable;
  final bool isMovable;
  final bool isBreakable;
  final bool isGrippable;
  final int currentHp;
  final int maxHp;
  final List<String> prerequisiteIds;

  bool get isDestroyed => interactionState == ObjectPhysicalInteractionState.destroyed || lifecycleState == ObjectLifecycleState.destroyed || currentHp <= 0;
  bool get isCarried => interactionState == ObjectPhysicalInteractionState.carried || interactionState == ObjectPhysicalInteractionState.gripped || lifecycleState == ObjectLifecycleState.carried || lifecycleState == ObjectLifecycleState.gripped;
  bool get isDelivered => interactionState == ObjectPhysicalInteractionState.delivered || lifecycleState == ObjectLifecycleState.delivered;
  bool get isPlaced => interactionState == ObjectPhysicalInteractionState.placed || lifecycleState == ObjectLifecycleState.placed;
  double get healthRatio => (currentHp / maxHp).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'world_x': worldX,
        'ground_y': groundY,
        'width': width,
        'height': height,
        'rotation_rad': rotationRad,
        'material_type': materialType.name,
        'weight_category': weightCategory.name,
        'interaction_state': interactionState.name,
        'lifecycle_state': lifecycleState.name,
        'is_targetable': isTargetable,
        'is_movable': isMovable,
        'is_breakable': isBreakable,
        'is_grippable': isGrippable,
        'current_hp': currentHp,
        'max_hp': maxHp,
        'prerequisite_ids': prerequisiteIds,
      };

  factory ConstructionObjectPhysicalState.fromJson(Map<String, dynamic> json) {
    return ConstructionObjectPhysicalState(
      id: json['id'] as String,
      type: json['type'] as String,
      worldX: (json['world_x'] as num).toDouble(),
      groundY: (json['ground_y'] as num).toDouble(),
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      rotationRad: (json['rotation_rad'] as num?)?.toDouble() ?? 0.0,
      materialType: ConstructionMaterialType.values.firstWhere(
        (e) => e.name == json['material_type'],
        orElse: () => ConstructionMaterialType.concrete,
      ),
      weightCategory: ObjectWeightCategory.values.firstWhere(
        (e) => e.name == json['weight_category'],
        orElse: () => ObjectWeightCategory.medium,
      ),
      interactionState: ObjectPhysicalInteractionState.values.firstWhere(
        (e) => e.name == json['interaction_state'],
        orElse: () => ObjectPhysicalInteractionState.idle,
      ),
      lifecycleState: ObjectLifecycleState.values.firstWhere(
        (e) => e.name == json['lifecycle_state'],
        orElse: () => ObjectLifecycleState.available,
      ),
      isTargetable: json['is_targetable'] as bool? ?? true,
      isMovable: json['is_movable'] as bool? ?? true,
      isBreakable: json['is_breakable'] as bool? ?? true,
      isGrippable: json['is_grippable'] as bool? ?? true,
      currentHp: json['current_hp'] as int? ?? 3,
      maxHp: json['max_hp'] as int? ?? 3,
      prerequisiteIds: json['prerequisite_ids'] is List
          ? (json['prerequisite_ids'] as List).map((e) => e.toString()).toList()
          : const <String>[],
    );
  }

  ConstructionObjectPhysicalState copyWith({
    String? id,
    String? type,
    double? worldX,
    double? groundY,
    double? width,
    double? height,
    double? rotationRad,
    ConstructionMaterialType? materialType,
    ObjectWeightCategory? weightCategory,
    ObjectPhysicalInteractionState? interactionState,
    ObjectLifecycleState? lifecycleState,
    bool? isTargetable,
    bool? isMovable,
    bool? isBreakable,
    bool? isGrippable,
    int? currentHp,
    int? maxHp,
    List<String>? prerequisiteIds,
  }) {
    return ConstructionObjectPhysicalState(
      id: id ?? this.id,
      type: type ?? this.type,
      worldX: worldX ?? this.worldX,
      groundY: groundY ?? this.groundY,
      width: width ?? this.width,
      height: height ?? this.height,
      rotationRad: rotationRad ?? this.rotationRad,
      materialType: materialType ?? this.materialType,
      weightCategory: weightCategory ?? this.weightCategory,
      interactionState: interactionState ?? this.interactionState,
      lifecycleState: lifecycleState ?? this.lifecycleState,
      isTargetable: isTargetable ?? this.isTargetable,
      isMovable: isMovable ?? this.isMovable,
      isBreakable: isBreakable ?? this.isBreakable,
      isGrippable: isGrippable ?? this.isGrippable,
      currentHp: currentHp ?? this.currentHp,
      maxHp: maxHp ?? this.maxHp,
      prerequisiteIds: prerequisiteIds ?? this.prerequisiteIds,
    );
  }
}
