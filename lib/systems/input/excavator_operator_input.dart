/// Operator actions supported by press-and-hold excavator controls.
enum OperatorControlAction {
  moveForward,
  moveReverse,
  cabinLeft,
  cabinRight,
  boomRaise,
  boomLower,
  stickExtend,
  stickRetract,
  bucketCurl,
  bucketOpen,
  dig,
  dump,
  breakAction,
  interactAction,
}

/// Zero-allocation held-input state for continuous excavator locomotion and joint controls.
///
/// Resets cleanly when touch cancels or app loses focus to prevent stuck controls.
class ExcavatorOperatorInput {
  bool moveForward = false;
  bool moveReverse = false;
  bool cabinLeft = false;
  bool cabinRight = false;
  bool boomRaise = false;
  bool boomLower = false;
  bool stickExtend = false;
  bool stickRetract = false;
  bool bucketCurl = false;
  bool bucketOpen = false;
  bool dig = false;
  bool dump = false;
  bool breakAction = false;
  bool interactAction = false;

  /// Horizontal locomotion axis: +1 forward, -1 reverse, 0 neutral.
  double get driveAxis {
    if (moveForward == moveReverse) return 0.0;
    return moveForward ? 1.0 : -1.0;
  }

  /// Cabin slew axis: +1 clockwise/right, -1 counter-clockwise/left.
  double get cabinAxis {
    if (cabinLeft == cabinRight) return 0.0;
    return cabinRight ? 1.0 : -1.0;
  }

  /// Boom pitch delta sign matching [ExcavatorRigPose.boomAngleDeg]:
  /// raising decreases angle toward `minBoomDeg` (-75°), lowering increases toward `maxBoomDeg` (+15°).
  double get boomAxis {
    if (boomRaise == boomLower) return 0.0;
    return boomRaise ? -1.0 : 1.0;
  }

  /// Stick extension delta sign matching [ExcavatorRigPose.stickAngleDeg]:
  /// extending decreases angle toward `minStickDeg` (10°), retracting increases toward `maxStickDeg` (145°).
  double get stickAxis {
    if (stickExtend == stickRetract) return 0.0;
    return stickExtend ? -1.0 : 1.0;
  }

  /// Bucket curl delta sign matching [ExcavatorRigPose.bucketAngleDeg]:
  /// curling increases angle toward `maxBucketDeg` (120°), opening decreases toward `minBucketDeg` (-60°).
  double get bucketAxis {
    if (bucketCurl == bucketOpen) return 0.0;
    return bucketCurl ? 1.0 : -1.0;
  }

  bool get hasAnyHeldInput =>
      moveForward ||
      moveReverse ||
      cabinLeft ||
      cabinRight ||
      boomRaise ||
      boomLower ||
      stickExtend ||
      stickRetract ||
      bucketCurl ||
      bucketOpen ||
      dig ||
      dump ||
      breakAction ||
      interactAction;

  void setAction(OperatorControlAction action, bool pressed) {
    switch (action) {
      case OperatorControlAction.moveForward:
        moveForward = pressed;
      case OperatorControlAction.moveReverse:
        moveReverse = pressed;
      case OperatorControlAction.cabinLeft:
        cabinLeft = pressed;
      case OperatorControlAction.cabinRight:
        cabinRight = pressed;
      case OperatorControlAction.boomRaise:
        boomRaise = pressed;
      case OperatorControlAction.boomLower:
        boomLower = pressed;
      case OperatorControlAction.stickExtend:
        stickExtend = pressed;
      case OperatorControlAction.stickRetract:
        stickRetract = pressed;
      case OperatorControlAction.bucketCurl:
        bucketCurl = pressed;
      case OperatorControlAction.bucketOpen:
        bucketOpen = pressed;
      case OperatorControlAction.dig:
        dig = pressed;
      case OperatorControlAction.dump:
        dump = pressed;
      case OperatorControlAction.breakAction:
        breakAction = pressed;
      case OperatorControlAction.interactAction:
        interactAction = pressed;
    }
  }

  void resetAll() {
    moveForward = false;
    moveReverse = false;
    cabinLeft = false;
    cabinRight = false;
    boomRaise = false;
    boomLower = false;
    stickExtend = false;
    stickRetract = false;
    bucketCurl = false;
    bucketOpen = false;
    dig = false;
    dump = false;
    breakAction = false;
    interactAction = false;
  }
}
