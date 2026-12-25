/// Active operator input state for the Cement Mixer Truck.
class CementMixerOperatorInput {
  bool driveForward = false;
  bool driveReverse = false;
  bool brake = false;

  void releaseAll() {
    driveForward = false;
    driveReverse = false;
    brake = false;
  }
}
