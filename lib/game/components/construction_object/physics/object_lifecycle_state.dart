/// Formal lifecycle state machine values for interactive construction objects.
enum ObjectLifecycleState {
  /// Object is available for interaction on site.
  available,

  /// Highlighted/targeted by active attachment tool in range.
  targeted,

  /// Clamped in grapple jaws.
  gripped,

  /// Actively carried across world by grapple attachment.
  carried,

  /// Released/dropped on site.
  released,

  /// Successfully delivered to designated material transport delivery zone.
  delivered,

  /// Successfully placed in designated precision placement zone.
  placed,

  /// Undamaged breakable obstacle.
  intact,

  /// Partially damaged by percussive breaker impact (has crack lines).
  damaged,

  /// Shattered by percussive breaker impact.
  destroyed,

  /// Generated debris pile resulting from shattered obstacle.
  debris,
}
