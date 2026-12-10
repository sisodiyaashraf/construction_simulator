/// Interaction lifecycle states for physical construction objects.
enum ObjectPhysicalInteractionState {
  /// Default undisturbed state.
  idle,

  /// Highlighted when equipped tool is within interaction reach and oriented.
  targeted,

  /// Damaged by percussive breaker impact (has crack overlays).
  damaged,

  /// Completely shattered/destroyed by percussive breaker (cleared).
  destroyed,

  /// Clamped in grapple jaws.
  gripped,

  /// Actively carried by grapple attachment across world.
  carried,

  /// Released/dropped on ground.
  released,

  /// Successfully delivered to designated transport delivery zone.
  delivered,

  /// Successfully positioned in designated precision placement zone.
  placed,
}
