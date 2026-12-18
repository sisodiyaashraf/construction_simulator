/// Supported equipment cargo types for Level 7 Lowboy Trailer.
enum LowboyCargoType {
  compactExcavator,
  steelBeams,
  concretePipe,
}

extension LowboyCargoTypeExtension on LowboyCargoType {
  String get displayName {
    switch (this) {
      case LowboyCargoType.compactExcavator:
        return 'COMPACT EXCAVATOR';
      case LowboyCargoType.steelBeams:
        return 'STEEL BEAMS';
      case LowboyCargoType.concretePipe:
        return 'CONCRETE PIPES';
    }
  }

  String get assetKey {
    switch (this) {
      case LowboyCargoType.compactExcavator:
        return 'cargo_excavator_compact';
      case LowboyCargoType.steelBeams:
        return 'cargo_steel_beams';
      case LowboyCargoType.concretePipe:
        return 'cargo_concrete_pipe';
    }
  }
}
