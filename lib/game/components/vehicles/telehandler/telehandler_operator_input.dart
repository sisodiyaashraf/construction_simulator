/// Held operator input state driving Telehandler locomotion, telescopic boom, and outriggers.
class TelehandlerOperatorInput {
  TelehandlerOperatorInput({
    this.isDrivingForward = false,
    this.isDrivingReverse = false,
    this.isBraking = false,
    this.isRaisingBoom = false,
    this.isLoweringBoom = false,
    this.isExtendingBoom = false,
    this.isRetractingBoom = false,
    this.isTiltingForkUp = false,
    this.isTiltingForkDown = false,
    this.isDeployingOutriggers = false,
    this.isRetractingOutriggers = false,
  });

  bool isDrivingForward;
  bool isDrivingReverse;
  bool isBraking;
  bool isRaisingBoom;
  bool isLoweringBoom;
  bool isExtendingBoom;
  bool isRetractingBoom;
  bool isTiltingForkUp;
  bool isTiltingForkDown;
  bool isDeployingOutriggers;
  bool isRetractingOutriggers;

  void releaseAll() {
    isDrivingForward = false;
    isDrivingReverse = false;
    isBraking = false;
    isRaisingBoom = false;
    isLoweringBoom = false;
    isExtendingBoom = false;
    isRetractingBoom = false;
    isTiltingForkUp = false;
    isTiltingForkDown = false;
    isDeployingOutriggers = false;
    isRetractingOutriggers = false;
  }
}
