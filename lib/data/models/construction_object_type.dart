/// Categories of construction objects, separating decorative scenery,
/// static collision objects, and interactive gameplay objects.
enum ObjectCategory {
  decorative,
  staticObstacle,
  interactive,
}

/// How an object responds to gameplay input.
enum ObjectInteraction {
  none,
  /// Responds to excavation/digging (e.g. can be dug up, moves when hit).
  diggable,
  /// Responds to dumping/loading (e.g. can receive deposited soil).
  dumpable,
  /// Responds to general gameplay actions (e.g. toggle, use).
  usable,
}

/// Types of construction objects for definition and categorization.
enum ConstructionObjectType {
  trafficCone,
  concreteRoadBarrier,
  constructionFencing,
  warningSign,
  concretePipe,
  rebarBundle,
  brickPallet,
  woodenPallet,
  materialStack,
  smallRock,
  concreteRubble,
  debrisPile,
  brokenConcrete,
  smallConstructionSign,
  workLight,
  materialContainer,
  staticMachinery,
  utilityPipe,
  distantBuilding,
  siteFence,
  materialStorage,
  staticMachinerySilhouette,
  foundationPiece,
  roadsideMaterial,
  roadworkEquipment,
  rubblePile,
  brokenConcretePiece,
  rock,
  scatteredDebris,
  materialContainer2,
}