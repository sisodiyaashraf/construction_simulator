/// Held operator input state driving Dump Truck locomotion and bed tipping.
class DumpTruckOperatorInput {
  DumpTruckOperatorInput({
    this.isDrivingForward = false,
    this.isDrivingReverse = false,
    this.isBraking = false,
    this.isRaisingBed = false,
    this.isLoweringBed = false,
  });

  bool isDrivingForward;
  bool isDrivingReverse;
  bool isBraking;
  bool isRaisingBed;
  bool isLoweringBed;

  void releaseAll() {
    isDrivingForward = false;
    isDrivingReverse = false;
    isBraking = false;
    isRaisingBed = false;
    isLoweringBed = false;
  }
}
