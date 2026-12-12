/// Operating mode for Heavy Haul Truck & Lowboy Trailer combination.
enum HeavyHaulOperatingMode {
  driving,
  rampAndCargo,
}

/// State container holding touch inputs for Heavy Haul operations.
class HeavyHaulOperatorInput {
  HeavyHaulOperatingMode activeMode = HeavyHaulOperatingMode.driving;

  // Driving Inputs
  bool moveForward = false;
  bool moveReverse = false;
  bool steerLeft = false;
  bool steerRight = false;
  bool brake = false;

  // Ramp & Cargo Loading Inputs
  bool deployRamps = false;
  bool retractRamps = false;
  bool secureCargo = false;
  bool releaseCargo = false;
  bool loadEquipment = false;

  void releaseAll() {
    moveForward = false;
    moveReverse = false;
    steerLeft = false;
    steerRight = false;
    brake = false;

    deployRamps = false;
    retractRamps = false;
    secureCargo = false;
    releaseCargo = false;
    loadEquipment = false;
  }
}
