/// Weight classification for physical construction site objects.
enum ObjectWeightCategory {
  /// Light objects (traffic cones, warning signs, small rocks) — easily handled.
  light,

  /// Medium objects (concrete pipes, rebar bundles, brick pallets) — grapple compatible.
  medium,

  /// Heavy objects (static machinery, foundation slabs, large containers) — stationary/immovable.
  heavy,
}
