import 'package:flutter/material.dart';

import '../physics/object_weight_category.dart';
import 'construction_material_type.dart';

/// Deterministic properties and mechanical behavior specifications for a construction material.
class ConstructionMaterialDefinition {
  const ConstructionMaterialDefinition({
    required this.type,
    required this.id,
    required this.displayName,
    required this.weightCategory,
    required this.breakResistance,
    required this.densityWeight,
    required this.primaryColor,
    required this.accentColor,
    this.isBreakable = true,
    this.isGrippable = true,
    this.isTransportable = true,
    this.isPlaceable = true,
  });

  final ConstructionMaterialType type;
  final String id;
  final String displayName;
  final ObjectWeightCategory weightCategory;

  /// Percussive breaker impacts required to shatter (e.g. 5 for reinforced concrete, 3 for concrete, 2 for rubble).
  final int breakResistance;

  /// Gameplay density weight factor for grapple capacity checks.
  final double densityWeight;

  final Color primaryColor;
  final Color accentColor;

  final bool isBreakable;
  final bool isGrippable;
  final bool isTransportable;
  final bool isPlaceable;

  static const ConstructionMaterialDefinition concreteDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.concrete,
    id: 'mat_concrete',
    displayName: 'Concrete',
    weightCategory: ObjectWeightCategory.medium,
    breakResistance: 3,
    densityWeight: 2.4,
    primaryColor: Color(0xFF9E9E9E),
    accentColor: Color(0xFF757575),
  );

  static const ConstructionMaterialDefinition reinforcedConcreteDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.reinforcedConcrete,
    id: 'mat_reinforced_concrete',
    displayName: 'Reinforced Concrete',
    weightCategory: ObjectWeightCategory.heavy,
    breakResistance: 5,
    densityWeight: 3.2,
    primaryColor: Color(0xFF616161),
    accentColor: Color(0xFF424242),
  );

  static const ConstructionMaterialDefinition looseRubbleDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.looseRubble,
    id: 'mat_loose_rubble',
    displayName: 'Loose Rubble',
    weightCategory: ObjectWeightCategory.light,
    breakResistance: 2,
    densityWeight: 1.6,
    primaryColor: Color(0xFF8D8D8D),
    accentColor: Color(0xFF6E6E6E),
  );

  static const ConstructionMaterialDefinition stoneDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.stone,
    id: 'mat_stone',
    displayName: 'Natural Stone',
    weightCategory: ObjectWeightCategory.medium,
    breakResistance: 4,
    densityWeight: 2.6,
    primaryColor: Color(0xFF78909C),
    accentColor: Color(0xFF546E7A),
  );

  static const ConstructionMaterialDefinition brickDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.brick,
    id: 'mat_brick',
    displayName: 'Masonry Brick',
    weightCategory: ObjectWeightCategory.medium,
    breakResistance: 2,
    densityWeight: 1.8,
    primaryColor: Color(0xFFB5651D),
    accentColor: Color(0xFF96501A),
  );

  static const ConstructionMaterialDefinition soilDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.soil,
    id: 'mat_soil',
    displayName: 'Excavated Soil',
    weightCategory: ObjectWeightCategory.light,
    breakResistance: 1,
    densityWeight: 1.5,
    primaryColor: Color(0xFF8D6E63),
    accentColor: Color(0xFF6D4C41),
    isBreakable: false,
  );

  static const ConstructionMaterialDefinition sandDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.sand,
    id: 'mat_sand',
    displayName: 'Granular Sand',
    weightCategory: ObjectWeightCategory.light,
    breakResistance: 1,
    densityWeight: 1.4,
    primaryColor: Color(0xFFF5DEB3),
    accentColor: Color(0xFFD2B48C),
    isBreakable: false,
  );

  static const ConstructionMaterialDefinition gravelDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.gravel,
    id: 'mat_gravel',
    displayName: 'Coarse Gravel',
    weightCategory: ObjectWeightCategory.light,
    breakResistance: 1,
    densityWeight: 1.7,
    primaryColor: Color(0xFFB0BEC5),
    accentColor: Color(0xFF90A4AE),
    isBreakable: false,
  );

  static const ConstructionMaterialDefinition timberDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.timber,
    id: 'mat_timber',
    displayName: 'Timber Structural Beam',
    weightCategory: ObjectWeightCategory.light,
    breakResistance: 2,
    densityWeight: 0.8,
    primaryColor: Color(0xFFD7B6A0),
    accentColor: Color(0xFFA1887F),
  );

  static const ConstructionMaterialDefinition metalDef =
      ConstructionMaterialDefinition(
    type: ConstructionMaterialType.metal,
    id: 'mat_metal',
    displayName: 'Structural Steel',
    weightCategory: ObjectWeightCategory.heavy,
    breakResistance: 999, // Unbreakable with breaker
    densityWeight: 7.8,
    primaryColor: Color(0xFF546E7A),
    accentColor: Color(0xFF37474F),
    isBreakable: false,
  );

  static const List<ConstructionMaterialDefinition> allMaterials = [
    concreteDef,
    reinforcedConcreteDef,
    looseRubbleDef,
    stoneDef,
    brickDef,
    soilDef,
    sandDef,
    gravelDef,
    timberDef,
    metalDef,
  ];

  static ConstructionMaterialDefinition forType(ConstructionMaterialType type) {
    switch (type) {
      case ConstructionMaterialType.concrete:
        return concreteDef;
      case ConstructionMaterialType.reinforcedConcrete:
        return reinforcedConcreteDef;
      case ConstructionMaterialType.looseRubble:
        return looseRubbleDef;
      case ConstructionMaterialType.stone:
        return stoneDef;
      case ConstructionMaterialType.brick:
        return brickDef;
      case ConstructionMaterialType.soil:
        return soilDef;
      case ConstructionMaterialType.sand:
        return sandDef;
      case ConstructionMaterialType.gravel:
        return gravelDef;
      case ConstructionMaterialType.timber:
        return timberDef;
      case ConstructionMaterialType.metal:
        return metalDef;
    }
  }
}
