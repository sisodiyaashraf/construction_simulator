/// Supported categories of construction objectives in the multi-objective mission system.
enum ConstructionObjectiveType {
  /// Excavate soil to target depth and volume inside excavation zone, then haul to disposal zone.
  excavation,

  /// Pickup a designated construction material from pickup zone and transport/deliver to delivery zone.
  materialTransport,

  /// Clear designated debris/obstacle objects from a target clearing zone.
  obstacleClearing,

  /// Prepare and compact roadbed subgrade across a designated preparation zone.
  roadbedPreparation,

  /// Pick up and position a material component precisely within a target placement zone.
  precisionPlacement,
}
