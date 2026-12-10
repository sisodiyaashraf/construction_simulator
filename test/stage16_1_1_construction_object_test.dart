import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/models/construction_object_definition.dart';
import 'package:construction_simulator/data/models/construction_object_instance.dart';
import 'package:construction_simulator/data/models/construction_object_type.dart';
import 'package:construction_simulator/game/components/construction_object/construction_object_component.dart';
import 'package:construction_simulator/game/components/construction_object/construction_object_layout.dart';
import 'package:construction_simulator/game/environment/construction_environment_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 16.1.1 — Construction Object Types & Definitions (Objective 2)', () {
    test('every enum constant in ConstructionObjectType is recognized', () {
      expect(ConstructionObjectType.values, isNotEmpty);
      expect(ConstructionObjectType.values.length, 30);
      for (final type in ConstructionObjectType.values) {
        expect(type.name, isNotEmpty);
      }
    });

    test('ConstructionObjectDefinition validates dimensions and handles categories', () {
      for (final type in ConstructionObjectType.values) {
        final def = ConstructionObjectDefinition(
          type: type,
          category: ObjectCategory.decorative,
          width: 30.0,
          height: 50.0,
          groundY: GameConstants.groundSurfaceY,
          interaction: ObjectInteraction.none,
        );

        expect(def.type, type);
        expect(def.category, ObjectCategory.decorative);
        expect(def.width, 30.0);
        expect(def.height, 50.0);
        expect(def.groundY, GameConstants.groundSurfaceY);
        expect(def.interaction, ObjectInteraction.none);
      }
    });

    test('ConstructionObjectInstance enforces positive dimensions and calculates bounds', () {
      const def = ConstructionObjectDefinition(
        type: ConstructionObjectType.concreteRoadBarrier,
        category: ObjectCategory.staticObstacle,
        width: 40.0,
        height: 80.0,
        groundY: 600.0,
        interaction: ObjectInteraction.none,
      );

      final instance = ConstructionObjectInstance(
        definition: def,
        worldX: 500.0,
        groundY: 600.0,
        variant: 1,
        seed: 42,
      );

      expect(instance.leftX, 480.0);
      expect(instance.rightX, 520.0);
      expect(instance.topY, 520.0);
      expect(instance.bottomY, 600.0);
      expect(instance.intersectsView(400.0, 500.0), isTrue);
      expect(instance.intersectsView(530.0, 600.0), isFalse);

      // Invalid negative width throws assertion error
      expect(
        () => ConstructionObjectInstance(
          definition: const ConstructionObjectDefinition(
            type: ConstructionObjectType.trafficCone,
            category: ObjectCategory.decorative,
            width: -10.0,
            height: 50.0,
            groundY: 600.0,
            interaction: ObjectInteraction.none,
          ),
          worldX: 100.0,
          groundY: 600.0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('Stage 16.1.1 — Deterministic Placement & Layout Stability (Objective 3)', () {
    test('identical seeds produce identical object placements', () {
      for (final type in ConstructionEnvironmentType.values) {
        final env = ConstructionEnvironmentConfig.forType(type);
        final layout1 = ConstructionObjectLayout(env);
        final layout2 = ConstructionObjectLayout(env);

        for (int cell = -5; cell <= 5; cell++) {
          final objs1 = layout1.constructionObjectsInCell(cell);
          final objs2 = layout2.constructionObjectsInCell(cell);
          expect(objs1.length, objs2.length, reason: '$type cell $cell');
          for (int i = 0; i < objs1.length; i++) {
            expect(objs1[i], equals(objs2[i]));
          }
        }
      }
    });

    test('different seeds or environments produce different layouts', () {
      final f = ConstructionObjectLayout(
        ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.foundationSite),
      );
      final r = ConstructionObjectLayout(
        ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.roadside),
      );
      expect(f.constructionObjectsInCell(0), isNot(equals(r.constructionObjectsInCell(0))));
    });

    test('placement is stable across camera movement and negative world coordinates', () {
      final env = ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.clearanceSite);
      final layout = ConstructionObjectLayout(env);

      // Query view spanning negative to positive coordinates
      final view1 = layout.constructionObjectsForView(
        viewLeft: -1600.0,
        viewRight: 1600.0,
        clearSpans: const [],
      );

      // Query sub-views
      final viewLeftNeg = layout.constructionObjectsForView(
        viewLeft: -1600.0,
        viewRight: 0.0,
        clearSpans: const [],
      );
      final viewRightPos = layout.constructionObjectsForView(
        viewLeft: 0.0,
        viewRight: 1600.0,
        clearSpans: const [],
      );

      expect(view1, isNotEmpty);
      expect(viewLeftNeg, isNotEmpty);
      expect(viewRightPos, isNotEmpty);

      // Re-querying after camera returns produces identical object instances (no duplication)
      final view1Again = layout.constructionObjectsForView(
        viewLeft: -1600.0,
        viewRight: 1600.0,
        clearSpans: const [],
      );
      expect(view1, equals(view1Again));
    });
  });

  group('Stage 16.1.1 — Rendering & Viewport Culling (Objective 4)', () {
    test('ConstructionObjectComponent culls off-screen objects and caches culled list', () {
      final env = ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.foundationSite);
      final layout = ConstructionObjectLayout(env);
      final component = ConstructionObjectComponent(
        environment: env,
        layout: layout,
        priority: 5,
      );

      expect(component.priority, 5);

      // Initial update for camera span [10, 790] (cell 0)
      component.updateCameraSpan(10.0, 790.0);
      final initialCount = component.renderedObjectCount;
      final refreshCount1 = component.cullRefreshCount;
      expect(initialCount, greaterThan(0));
      expect(refreshCount1, 1);

      // Subsequent update with same cell range (cell 0 to cell 0) is a cheap no-op (cached)
      component.updateCameraSpan(20.0, 780.0);
      expect(component.cullRefreshCount, refreshCount1);

      // Update to far camera span updates culling list
      component.updateCameraSpan(5000.0, 5800.0);
      expect(component.cullRefreshCount, 2);

      for (final obj in component.cachedObjects) {
        expect(obj.rightX, greaterThanOrEqualTo(4800.0));
        expect(obj.leftX, lessThanOrEqualTo(6400.0));
      }
    });

    test('all rendered objects anchor to groundY', () {
      final env = ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.foundationSite);
      final layout = ConstructionObjectLayout(env);
      final view = layout.constructionObjectsForView(
        viewLeft: -800.0,
        viewRight: 2400.0,
        clearSpans: const [],
      );
      for (final obj in view) {
        expect(obj.groundY, GameConstants.groundSurfaceY);
      }
    });
  });

  group('Stage 16.1.1 — Collision & Interaction Boundaries (Objective 5)', () {
    test('decorative and static obstacle categories are accurately categorized', () {
      final env = ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.foundationSite);
      final layout = ConstructionObjectLayout(env);
      final objs = layout.constructionObjectsInCell(0);

      final decorative = objs.where((o) => o.definition.category == ObjectCategory.decorative);
      final staticObstacles = objs.where((o) => o.definition.category == ObjectCategory.staticObstacle);
      final interactive = objs.where((o) => o.definition.category == ObjectCategory.interactive);

      expect(decorative, isNotEmpty);
      expect(staticObstacles, isNotEmpty);
      // Currently interactive objects are categorized or held decorative/static without modifying soil/physics directly
      expect(interactive.length, equals(0));
    });

    test('clear spans prevent objects in excavation and disposal zones', () {
      for (final type in ConstructionEnvironmentType.values) {
        final env = ConstructionEnvironmentConfig.forType(type);
        final layout = ConstructionObjectLayout(env);
        final clearSpans = [
          (minX: 200.0, maxX: 600.0),
          (minX: 1000.0, maxX: 1400.0),
        ];

        final view = layout.constructionObjectsForView(
          viewLeft: 0.0,
          viewRight: 1600.0,
          clearSpans: clearSpans,
        );

        for (final obj in view) {
          expect(obj.isInClearSpan(clearSpans), isFalse,
              reason: 'Object ${obj.definition.type} at ${obj.worldX} should not be in clear span');
        }
      }
    });
  });

  group('Stage 16.1.1 — All Three Environments Verification (Objective 6)', () {
    test('foundation, roadside, clearance site each produce valid object layouts', () {
      for (final type in ConstructionEnvironmentType.values) {
        final env = ConstructionEnvironmentConfig.forType(type);
        final layout = ConstructionObjectLayout(env);
        final view = layout.constructionObjectsForView(
          viewLeft: 0.0,
          viewRight: 1600.0,
          clearSpans: const [],
        );

        expect(view, isNotEmpty, reason: '$type should generate objects');
        for (final obj in view) {
          expect(obj.definition.width, greaterThan(0));
          expect(obj.definition.height, greaterThan(0));
          expect(obj.worldX, greaterThanOrEqualTo(-200.0));
          expect(obj.worldX, lessThanOrEqualTo(2400.0));
        }
      }
    });

    test('environment profile update cleanly updates ConstructionObjectComponent', () {
      final envFoundation = ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.foundationSite);
      final envRoadside = ConstructionEnvironmentConfig.forType(ConstructionEnvironmentType.roadside);

      final component = ConstructionObjectComponent(
        environment: envFoundation,
        layout: ConstructionObjectLayout(envFoundation),
      );

      component.updateCameraSpan(0.0, 800.0);
      final countFoundation = component.cachedObjects.length;

      component.setEnvironment(envRoadside);
      component.updateCameraSpan(0.0, 800.0);
      final countRoadside = component.cachedObjects.length;

      expect(component.environment.type, ConstructionEnvironmentType.roadside);
      expect(countFoundation, greaterThan(0));
      expect(countRoadside, greaterThan(0));
    });
  });
}
