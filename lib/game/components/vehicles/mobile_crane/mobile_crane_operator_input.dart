/// Active operating mode for Mobile Crane touch controls.
enum MobileCraneOperatingMode {
  driving,
  outriggers,
  superstructureSlew,
  boomAndWinch,
}

/// State container holding touch inputs for Mobile Crane operations.
class MobileCraneOperatorInput {
  MobileCraneOperatingMode activeMode = MobileCraneOperatingMode.driving;

  // Driving Inputs
  bool moveForward = false;
  bool moveReverse = false;
  bool steerLeft = false;
  bool steerRight = false;
  bool brake = false;

  // Outrigger Inputs
  bool deployOutriggers = false;
  bool retractOutriggers = false;

  // Superstructure Slewing Inputs
  bool rotateLeft = false;
  bool rotateRight = false;

  // Boom & Winch Inputs
  bool raiseBoom = false;
  bool lowerBoom = false;
  bool extendBoom = false;
  bool retractBoom = false;
  bool lowerHook = false;
  bool raiseHook = false;
  bool attachCargo = false;
  bool releaseCargo = false;

  void releaseAll() {
    moveForward = false;
    moveReverse = false;
    steerLeft = false;
    steerRight = false;
    brake = false;

    deployOutriggers = false;
    retractOutriggers = false;

    rotateLeft = false;
    rotateRight = false;

    raiseBoom = false;
    lowerBoom = false;
    extendBoom = false;
    retractBoom = false;
    lowerHook = false;
    raiseHook = false;
    attachCargo = false;
    releaseCargo = false;
  }
}
