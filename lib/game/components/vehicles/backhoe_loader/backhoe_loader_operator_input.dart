/// Active mode for Backhoe Loader touch controls.
enum BackhoeOperatingMode {
  driving,
  frontLoader,
  rearExcavator,
  stabilizers,
}

/// State container holding touch inputs for Backhoe Loader operations.
class BackhoeLoaderOperatorInput {
  BackhoeOperatingMode activeMode = BackhoeOperatingMode.driving;

  // Driving Inputs
  bool moveForward = false;
  bool moveReverse = false;
  bool brake = false;

  // Front Loader Inputs
  bool frontArmUp = false;
  bool frontArmDown = false;
  bool frontBucketCurl = false;
  bool frontBucketDump = false;

  // Rear Excavator Inputs
  bool rearBoomUp = false;
  bool rearBoomDown = false;
  bool rearDipperExtend = false;
  bool rearDipperRetract = false;
  bool rearBucketCurl = false;
  bool rearBucketDump = false;

  // Stabilizer Inputs
  bool deployStabilizers = false;
  bool retractStabilizers = false;

  void releaseAll() {
    moveForward = false;
    moveReverse = false;
    brake = false;

    frontArmUp = false;
    frontArmDown = false;
    frontBucketCurl = false;
    frontBucketDump = false;

    rearBoomUp = false;
    rearBoomDown = false;
    rearDipperExtend = false;
    rearDipperRetract = false;
    rearBucketCurl = false;
    rearBucketDump = false;

    deployStabilizers = false;
    retractStabilizers = false;
  }
}
