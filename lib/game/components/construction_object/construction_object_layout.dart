import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/models/construction_object_definition.dart';
import 'package:construction_simulator/data/models/construction_object_instance.dart';
import 'package:construction_simulator/data/models/construction_object_type.dart';
import 'package:construction_simulator/game/environment/construction_environment_config.dart';

/// Deterministic, infinite world-space object layout for one environment.
/// Objects are generated per 800px world cell (aligned with terrain segments)
/// from a hash of (environmentSeed, cell, slot), so placement is stable
/// across frames, camera movement, restarts, and devices, with zero duplication.
/// [constructionObjectsForView] only materialises cells intersecting the
/// requested view, which is how the renderer culls off-screen objects.
class ConstructionObjectLayout {
  ConstructionObjectLayout(this.environment);

  final ConstructionEnvironmentConfig environment;

  /// Width of one deterministic object cell in world units.
  static const double cellWidth = 800.0;

  /// Objects from cells intersecting [viewLeft, viewRight], filtered to
  /// exclude objects in clear spans, sorted by world X. Pure and
  /// allocation-light: callers refresh only when the visible cell range
  /// changes.
  List<ConstructionObjectInstance> constructionObjectsForView({
    required double viewLeft,
    required double viewRight,
    required List<({double minX, double maxX})> clearSpans,
  }) {
    final firstCell = (viewLeft / cellWidth).floor();
    final lastCell = (viewRight / cellWidth).floor();
    final out = <ConstructionObjectInstance>[];
    for (int cell = firstCell; cell <= lastCell; cell++) {
      for (final obj in constructionObjectsInCell(cell)) {
        if (!obj.isInClearSpan(clearSpans)) {
          out.add(obj);
        }
      }
    }
    out.sort((a, b) => a.worldX.compareTo(b.worldX));
    return out;
  }

  /// Number of cells intersecting [viewLeft, viewRight] (culling tests).
  int cellCountForView(double viewLeft, double viewRight) =>
      ((viewRight / cellWidth).floor() - (viewLeft / cellWidth).floor() + 1);

  /// All objects generated for a single world cell (deterministic).
  List<ConstructionObjectInstance> constructionObjectsInCell(int cell) {
    final rng = _CellRandom(environment.decorationSeed, cell);
    final cellStartX = cell * cellWidth;
    final gy = GameConstants.groundSurfaceY;
    final out = <ConstructionObjectInstance>[];

    void add(ConstructionObjectDefinition def, double offsetInCell,
        double width, double height, {double? groundY}) {
      out.add(ConstructionObjectInstance(
        definition: def,
        worldX: cellStartX + offsetInCell,
        groundY: groundY ?? gy,
        variant: rng.nextInt(1 << 30),
        seed: rng.nextInt(1 << 30),
      ));
    }

    switch (environment.type) {
      case ConstructionEnvironmentType.foundationSite:
        // Safety objects
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.trafficCone,
          category: ObjectCategory.decorative,
          width: 30,
          height: 50,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            60 + rng.nextDouble() * 680,
            30, 50);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.concreteRoadBarrier,
          category: ObjectCategory.staticObstacle,
          width: 40,
          height: 80,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            120 + rng.nextDouble() * 560,
            40, 80);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.constructionFencing,
          category: ObjectCategory.decorative,
          width: 50,
          height: 100,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            60 + rng.nextDouble() * 680,
            50, 100);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.warningSign,
          category: ObjectCategory.decorative,
          width: 66,
          height: 80,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            80 + rng.nextDouble() * 640,
            66, 80);
        // Construction materials
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.rebarBundle,
          category: ObjectCategory.staticObstacle,
          width: 22,
          height: 70,
          groundY: gy,
          interaction: ObjectInteraction.diggable,
        ),
            60 + rng.nextDouble() * 680,
            22, 70);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.brickPallet,
          category: ObjectCategory.staticObstacle,
          width: 44,
          height: 56,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            60 + rng.nextDouble() * 680,
            44, 56);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.materialStack,
          category: ObjectCategory.staticObstacle,
          width: 50,
          height: 80,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            60 + rng.nextDouble() * 680,
            50, 80);
        // Ground objects
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.smallRock,
          category: ObjectCategory.decorative,
          width: 30,
          height: 30,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            60 + rng.nextDouble() * 680,
            30, 30);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.concreteRubble,
          category: ObjectCategory.decorative,
          width: 30,
          height: 40,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            60 + rng.nextDouble() * 680,
            30, 40);
        // Site equipment decorations
        if (rng.nextDouble() < 0.55) {
          add(ConstructionObjectDefinition(
            type: ConstructionObjectType.staticMachinery,
            category: ObjectCategory.decorative,
            width: 150,
            height: 120,
            groundY: gy,
            interaction: ObjectInteraction.none,
          ),
              100 + rng.nextDouble() * 600,
              150, 120);
        }
        if (rng.nextDouble() < 0.5) {
          add(ConstructionObjectDefinition(
            type: ConstructionObjectType.workLight,
            category: ObjectCategory.decorative,
            width: 40,
            height: 60,
            groundY: gy,
            interaction: ObjectInteraction.none,
          ),
              80 + rng.nextDouble() * 640,
              40, 60);
        }
        break;

      case ConstructionEnvironmentType.roadside:
        // Safety objects
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.trafficCone,
          category: ObjectCategory.decorative,
          width: 30,
          height: 50,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            70 + rng.nextDouble() * 660,
            30, 50);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.trafficCone,
          category: ObjectCategory.decorative,
          width: 30,
          height: 50,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            70 + rng.nextDouble() * 660,
            30, 50);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.concreteRoadBarrier,
          category: ObjectCategory.staticObstacle,
          width: 40,
          height: 80,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            100 + rng.nextDouble() * 600,
            40, 80);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.roadsideMaterial,
          category: ObjectCategory.decorative,
          width: 30,
          height: 50,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            70 + rng.nextDouble() * 660,
            30, 50);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.roadworkEquipment,
          category: ObjectCategory.staticObstacle,
          width: 35,
          height: 60,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            90 + rng.nextDouble() * 620,
            35, 60);
        break;

      case ConstructionEnvironmentType.clearanceSite:
        // Ground objects
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.smallRock,
          category: ObjectCategory.decorative,
          width: 30,
          height: 30,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            90 + rng.nextDouble() * 620,
            30, 30);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.concreteRubble,
          category: ObjectCategory.decorative,
          width: 30,
          height: 40,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            70 + rng.nextDouble() * 660,
            30, 40);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.debrisPile,
          category: ObjectCategory.decorative,
          width: 42,
          height: 50,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            70 + rng.nextDouble() * 660,
            42, 50);
        // Construction materials
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.materialContainer,
          category: ObjectCategory.staticObstacle,
          width: 54,
          height: 70,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            120 + rng.nextDouble() * 560,
            54, 70);
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.brokenConcrete,
          category: ObjectCategory.decorative,
          width: 72,
          height: 72,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            90 + rng.nextDouble() * 620,
            72, 72);
        // Site equipment decorations
        add(ConstructionObjectDefinition(
          type: ConstructionObjectType.siteFence,
          category: ObjectCategory.decorative,
          width: 400,
          height: 800,
          groundY: gy,
          interaction: ObjectInteraction.none,
        ),
            cellStartX + 0 - cellStartX + 400,
            400, 800);
        if (rng.nextDouble() < 0.5) {
          add(ConstructionObjectDefinition(
            type: ConstructionObjectType.materialStorage,
            category: ObjectCategory.staticObstacle,
            width: 60,
            height: 80,
            groundY: gy,
            interaction: ObjectInteraction.none,
          ),
              120 + rng.nextDouble() * 560,
              60, 80);
        }
        break;
    }
    return out;
  }
}

/// Small deterministic PRNG seeded by (seed, cell) — identical object layouts
/// on every run and device. Not cryptographic; just stable hashing.
class _CellRandom {
  _CellRandom(int envSeed, int cell) {
    _state = (envSeed * 2654435761 + cell * 40503 + 0x9E3779B9) & 0xFFFFFFFF;
    if (_state == 0) _state = 0x1234567;
  }

  int _state = 1;

  int _next() {
    // xorshift32
    _state ^= (_state << 13) & 0xFFFFFFFF;
    _state ^= (_state >> 17) & 0xFFFFFFFF;
    _state ^= (_state << 5) & 0xFFFFFFFF;
    _state &= 0xFFFFFFFF;
    return _state;
  }

  double nextDouble() => _next() / 4294967296.0;

  int nextInt(int max) {
    if (max <= 0) return 0;
    return (_next() % max).abs();
  }
}