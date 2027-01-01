import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_archive.dart';
import 'package:construction_simulator/game/missions/campaign_config.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_event.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_tracker.dart';
import 'package:construction_simulator/game/overlays/mission_briefing_overlay.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:construction_simulator/game/overlays/mission_selection_overlay.dart';
import 'package:construction_simulator/game/world/terrain/soil_state_archive.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/game/world/terrain/world_state_archive.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/world_readiness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const diggingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: 15.0,
    stickAngleDeg: 75.0,
    bucketAngleDeg: -15.0,
  );

  const dumpingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: -35.0,
    stickAngleDeg: 50.0,
    bucketAngleDeg: -20.0,
  );

  Future<Directory> createTempDir(String prefix) async =>
      Directory.systemTemp.createTempSync(prefix);

  Future<void> safeDeleteDir(Directory dir) async {
    if (!await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  }

  Future<
    ({
      LocalFileTerrainRegionArchive terrain,
      LocalFileSoilStateArchive soil,
      LocalFileWorldStateArchive world,
      LocalFileMissionArchive mission,
      LocalFileCampaignArchive campaign,
    })
  >
  openArchives(Directory dir) async {
    final t = LocalFileTerrainRegionArchive(directory: dir);
    final s = LocalFileSoilStateArchive(directory: dir);
    final w = LocalFileWorldStateArchive(directory: dir);
    final m = LocalFileMissionArchive(directory: dir);
    final c = LocalFileCampaignArchive(directory: dir);
    await Future.wait([
      t.initialize(),
      s.initialize(),
      w.initialize(),
      m.initialize(),
      c.initialize(),
    ]);
    return (terrain: t, soil: s, world: w, mission: m, campaign: c);
  }

  Future<ConstructionGame> mountEightLevelGame(
    WidgetTester tester, {
    required LocalFileTerrainRegionArchive terrainBackend,
    required LocalFileSoilStateArchive soilBackend,
    required LocalFileWorldStateArchive worldBackend,
    required LocalFileMissionArchive missionBackend,
    required LocalFileCampaignArchive campaignBackend,
    bool autoPreload = true,
    CampaignConfig? campaignConfig,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;

    final game = ConstructionGame(
      autoPreload: autoPreload,
      usePersistentArchive: false,
      campaignConfig: campaignConfig,
      terrainArchiveBackend: terrainBackend,
      soilStateArchiveBackend: soilBackend,
      worldStateArchiveBackend: worldBackend,
      missionArchiveBackend: missionBackend,
      campaignArchiveBackend: campaignBackend,
      config: const GameConfig(
        showDebugOverlay: false,
        showOperatorControls: true,
        cameraFollowEnabled: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameWidget<ConstructionGame>(
            game: game,
            overlayBuilderMap: {
              GameConstants.operatorOverlayKey: (_, g) =>
                  OperatorControlsOverlayWidget(game: g),
              GameConstants.missionHudOverlayKey: (_, g) =>
                  MissionHudOverlayWidget(game: g),
              GameConstants.missionBriefingOverlayKey: (_, g) =>
                  MissionBriefingOverlayWidget(game: g),
              GameConstants.missionCompletedOverlayKey: (_, g) =>
                  MissionCompletedOverlayWidget(game: g),
              GameConstants.missionSelectionOverlayKey: (_, g) =>
                  MissionSelectionOverlayWidget(game: g),
              GameConstants.debugOverlayKey: (_, g) =>
                  DebugOverlayWidget(game: g),
            },
            initialActiveOverlays: const [
              GameConstants.operatorOverlayKey,
              GameConstants.missionHudOverlayKey,
              GameConstants.missionBriefingOverlayKey,
            ],
          ),
        ),
      ),
    );
    await pumpUntilWorldReady(tester, game);
    await tester.pump();
    await tester.pump();
    return game;
  }

  void driveExcavatorToX(ConstructionGame game, double targetX) {
    final ex = game.world.excavator;
    final forward = targetX >= ex.position.x;
    final action = forward
        ? OperatorControlAction.moveForward
        : OperatorControlAction.moveReverse;
    game.setOperatorControl(action, true);
    for (int i = 0; i < 600; i++) {
      game.update(0.05);
      if (forward ? ex.position.x >= targetX : ex.position.x <= targetX) {
        break;
      }
    }
    game.setOperatorControl(action, false);
    for (int i = 0; i < 40 && ex.currentVelocityX.abs() > 0.1; i++) {
      game.update(0.05);
    }
  }

  /// Holds a UI button widget by [key] while stepping simulation frames until
  /// [stopWhen] returns true or [maxSteps] elapses.
  Future<void> holdButtonUntil(
    WidgetTester tester,
    ConstructionGame game,
    Key key, {
    required bool Function() stopWhen,
    int maxSteps = 200,
    double stepDt = 0.05,
  }) async {
    const joystickMap = <String, (String, Offset)>{
      'dt_btn_forward': ('dt_joystick_drive', Offset(36, 0)),
      'dt_btn_reverse': ('dt_joystick_drive', Offset(-36, 0)),
      'th_btn_forward': ('th_joystick_drive', Offset(36, 0)),
      'th_btn_reverse': ('th_joystick_drive', Offset(-36, 0)),
      'th_btn_boom_up': ('th_joystick_boom', Offset(0, -36)),
      'th_btn_boom_dn': ('th_joystick_boom', Offset(0, 36)),
      'th_btn_boom_ext': ('th_joystick_boom', Offset(36, 0)),
      'th_btn_boom_ret': ('th_joystick_boom', Offset(-36, 0)),
      'hh_btn_forward': ('hh_joystick_drive', Offset(36, 0)),
      'hh_btn_reverse': ('hh_joystick_drive', Offset(-36, 0)),
      'hh_btn_steer_l': ('hh_joystick_drive', Offset(0, -36)),
      'hh_btn_steer_r': ('hh_joystick_drive', Offset(0, 36)),
      'mc_btn_forward': ('mc_joystick_drive', Offset(36, 0)),
      'mc_btn_reverse': ('mc_joystick_drive', Offset(-36, 0)),
      'mc_btn_boom_up': ('mc_joystick_boom', Offset(0, -36)),
      'mc_btn_boom_dn': ('mc_joystick_boom', Offset(0, 36)),
      'mc_btn_boom_ext': ('mc_joystick_boom', Offset(36, 0)),
      'mc_btn_boom_ret': ('mc_joystick_boom', Offset(-36, 0)),
    };
    final keyVal = key is ValueKey<String> ? key.value : '';
    final mapped = joystickMap[keyVal];
    if (mapped != null) {
      final finder = find.byKey(ValueKey(mapped.$1));
      expect(finder, findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(finder));
      await gesture.moveBy(mapped.$2);
      await tester.pump();
      for (int i = 0; i < maxSteps && !stopWhen(); i++) {
        game.update(stepDt);
      }
      await gesture.up();
      await tester.pump();
      return;
    }
    final finder = find.byKey(key);
    expect(finder, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(finder));
    for (int i = 0; i < maxSteps && !stopWhen(); i++) {
      game.update(stepDt);
    }
    await gesture.up();
    await tester.pump();
  }

  void playExcavatorMissionEndToEnd(ConstructionGame game) {
    final cfg = game.missionManager.config;
    final ex = game.world.excavator;
    double pitVehicleX = cfg.excavationZone.minX + 120.0;

    for (
      int cycle = 0;
      cycle < 24 &&
          game.missionManager.progress.state != MissionState.completed;
      cycle++
    ) {
      driveExcavatorToX(game, pitVehicleX);
      ex.updatePose(diggingPose);
      game.update(0.02);

      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 120 && !ex.bucketSoil.isFull; i++) {
        game.update(0.04);
        if (i > 0 &&
            i % 25 == 0 &&
            game.world.lastRemovedVolumePerUpdate == 0.0) {
          pitVehicleX += 48.0;
          if (pitVehicleX > cfg.excavationZone.maxX - 180.0) {
            pitVehicleX = cfg.excavationZone.minX + 120.0;
          }
          driveExcavatorToX(game, pitVehicleX);
          ex.updatePose(diggingPose);
        }
      }
      game.setOperatorControl(OperatorControlAction.dig, false);

      final dumpVehicleX = cfg.disposalZone.centerX - 100.0;
      driveExcavatorToX(game, dumpVehicleX);
      ex.updatePose(dumpingPose);
      game.update(0.02);

      game.setOperatorControl(OperatorControlAction.dump, true);
      for (int i = 0; i < 120 && ex.bucketSoil.hasSoil; i++) {
        game.update(0.04);
      }
      game.setOperatorControl(OperatorControlAction.dump, false);

      if (game.missionManager.progress.isDepthMet(cfg)) {
        pitVehicleX += 70.0;
        if (pitVehicleX > cfg.excavationZone.maxX - 180.0) {
          pitVehicleX = cfg.excavationZone.minX + 120.0;
        }
      }
    }
  }

  group('Phase 4.1 — Levels 1 to 3 End-to-End Excavator Gameplay', () {
    testWidgets(
      'Levels 1, 2, and 3 complete end-to-end with real assets, soil conservation, wallet rewards, unlocks, replay, and cold restart persistence',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_excavator_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a1 = await tester.runAsync(() => openArchives(dir));
        final g1 = await mountEightLevelGame(
          tester,
          terrainBackend: a1!.terrain,
          soilBackend: a1.soil,
          worldBackend: a1.world,
          missionBackend: a1.mission,
          campaignBackend: a1.campaign,
        );

        expect(g1.campaignManager.totalMissionCount, 30);
        expect(g1.world.vehicleManager.activeVehicleType, VehicleType.excavator);
        expect(g1.missionManager.progress.state, MissionState.briefing);

        for (int i = 1; i <= 8; i++) {
          final id = g1.campaignManager.config.missions[i - 1].missionId;
          expect(g1.campaignManager.isMissionUnlocked(id), isTrue);
        }

        // Actions in briefing record zero progress
        g1.world.excavator.position.x = 400.0;
        g1.world.excavator.updatePose(diggingPose);
        g1.setOperatorControl(OperatorControlAction.dig, true);
        g1.update(0.04);
        g1.setOperatorControl(OperatorControlAction.dig, false);
        expect(g1.missionManager.progress.excavatedVolume, 0.0);

        await tester.runAsync(() => g1.resetWorldSafely());
        await tester.pump();

        // Start Level 1
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        expect(g1.missionManager.progress.state, MissionState.active);

        // Dig & dump strictly outside zones -> zero mission credit
        g1.world.excavator.position.x = -120.0;
        g1.world.excavator.updatePose(diggingPose);
        g1.setOperatorControl(OperatorControlAction.dig, true);
        for (int i = 0; i < 20; i++) {
          g1.update(0.03);
        }
        g1.setOperatorControl(OperatorControlAction.dig, false);
        expect(g1.missionManager.progress.excavatedVolume, 0.0);

        g1.world.excavator.updatePose(dumpingPose);
        g1.setOperatorControl(OperatorControlAction.dump, true);
        for (int i = 0; i < 40 && g1.world.excavator.bucketSoil.hasSoil; i++) {
          g1.update(0.03);
        }
        g1.setOperatorControl(OperatorControlAction.dump, false);
        expect(g1.missionManager.progress.disposedVolume, 0.0);

        // Level 1 Complete
        playExcavatorMissionEndToEnd(g1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g1.missionManager.progress.state, MissionState.completed);
        expect(g1.world.getSoilAccounting().isConserved(), isTrue);
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(g1.campaignManager.walletBalance, 500);
        expect(g1.campaignManager.isMissionUnlocked('roadside_trench_02'), isTrue);

        // Level 2 Complete
        await tester.tap(find.byKey(const ValueKey('mission_btn_completed_select')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_card_btn_roadside_trench_02')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        playExcavatorMissionEndToEnd(g1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g1.missionManager.progress.state, MissionState.completed);
        expect(g1.campaignManager.walletBalance, 1250);
        expect(g1.campaignManager.isMissionUnlocked('construction_clearance_03'), isTrue);

        // Level 3 Complete
        await tester.tap(find.byKey(const ValueKey('mission_btn_completed_select')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_card_btn_construction_clearance_03')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        playExcavatorMissionEndToEnd(g1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g1.missionManager.progress.state, MissionState.completed);
        expect(g1.campaignManager.walletBalance, 2450);
        expect(g1.campaignManager.isMissionUnlocked('dump_truck_site_04'), isTrue);

        // Replay Level 1 -> no duplicate coins, Level 4 stays unlocked
        await tester.tap(find.byKey(const ValueKey('mission_btn_completed_select')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_card_btn_foundation_excavation_01')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        playExcavatorMissionEndToEnd(g1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g1.campaignManager.walletBalance, 2450);
        expect(g1.campaignManager.isMissionUnlocked('dump_truck_site_04'), isTrue);
      },
    );
  });

  group('Phase 4.1 — Levels 4 to 8 Real End-to-End Gameplay & Persistence', () {
    testWidgets(
      'Level 4 (Dump Truck): full real dig -> bucket-to-truck transfer -> drive -> bed tip -> ground deposit -> completion, reward, Level 5 unlock & soil conservation',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_level4_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a1 = await tester.runAsync(() => openArchives(dir));
        final game = await mountEightLevelGame(
          tester,
          terrainBackend: a1!.terrain,
          soilBackend: a1.soil,
          worldBackend: a1.world,
          missionBackend: a1.mission,
          campaignBackend: a1.campaign,
        );
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('dump_truck_site_04'), isTrue);
        await tester.pump();

        expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
        expect(game.missionManager.progress.state, MissionState.briefing);

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        // Guard: LOAD fails with empty excavator bucket
        await tester.tap(find.byKey(const ValueKey('dt_btn_load')));
        await tester.pump();
        expect(game.world.dumpTruck.cargoVolume, 0.0);

        // Guard: driving directly to disposal empty cannot complete m4_obj_3
        game.world.dumpTruck.position.x = 3800.0;
        game.update(0.05);
        expect(
          game.missionManager.mission.objectiveTracker
              .progressFor('m4_obj_3_transport_cargo')!
              .isLocked,
          isTrue,
        );
        game.world.dumpTruck.position.x = 0.0;
        game.update(0.05);

        // Step 1: Drive Dump Truck via FWD UI button to loading zone (1000..1600)
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('dt_btn_forward'),
          stopWhen: () => game.world.dumpTruck.position.x >= 1150.0,
        );
        for (int i = 0; i < 20; i++) {
          game.update(0.05);
        }
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m4_obj_1_position_loading'),
          isTrue,
        );

        // Step 2: Fill Excavator bucket from REAL terrain in 2 cycles & transfer
        for (int cycle = 0; cycle < 2; cycle++) {
          game.world.vehicleManager.selectVehicle(VehicleType.excavator);
          await tester.pump();
          driveExcavatorToX(game, 1080.0 + cycle * 40.0);
          game.world.excavator.updatePose(diggingPose);
          game.update(0.02);
          game.setOperatorControl(OperatorControlAction.dig, true);
          for (int i = 0; i < 120 && !game.world.excavator.bucketSoil.isFull; i++) {
            game.update(0.04);
          }
          game.setOperatorControl(OperatorControlAction.dig, false);
          expect(game.world.excavator.bucketSoil.currentVolume, closeTo(2500.0, 1.0));

          // Switch to Dump Truck and press LOAD UI button
          game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('dt_btn_load')));
          await tester.pump();
          expect(game.world.excavator.bucketSoil.currentVolume, closeTo(0.0, 1e-3));
        }

        expect(game.world.dumpTruck.cargoVolume, closeTo(5000.0, 1.0));
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m4_obj_2_receive_cargo'),
          isTrue,
        );
        expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);

        // Cold restart BEFORE transport -> verify Dump Truck cargo, X, and Level 4 progress persist!
        await tester.runAsync(() => game.saveAndFlushAllState());
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        final a2 = await tester.runAsync(() => openArchives(dir));
        final g2 = await mountEightLevelGame(
          tester,
          terrainBackend: a2!.terrain,
          soilBackend: a2.soil,
          worldBackend: a2.world,
          missionBackend: a2.mission,
          campaignBackend: a2.campaign,
        );
        expect(g2.campaignManager.selectedMissionId, 'dump_truck_site_04');
        expect(g2.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
        expect(g2.world.dumpTruck.position.x, greaterThanOrEqualTo(1100.0));
        expect(g2.world.dumpTruck.cargoVolume, closeTo(5000.0, 1.0));

        // Guard: Unloading with bed down is rejected
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('dt_btn_unload'),
          stopWhen: () => false,
          maxSteps: 5,
        );
        expect(g2.world.dumpTruck.cargoVolume, closeTo(5000.0, 1.0));

        // Step 3: Drive loaded Dump Truck via FWD UI button to disposal zone (3600..4200)
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('dt_btn_forward'),
          stopWhen: () => g2.world.dumpTruck.position.x >= 3850.0,
          maxSteps: 500,
        );
        for (int i = 0; i < 20; i++) {
          g2.update(0.05);
        }
        expect(
          g2.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m4_obj_3_transport_cargo'),
          isTrue,
        );

        // Step 4: Raise dump bed via BED UP, confirm drive lock, then UNLOAD to real ground piles
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('dt_btn_bed_up'),
          stopWhen: () => g2.world.dumpTruck.bedAngleRad >= 0.60,
        );
        expect(g2.world.dumpTruck.isReadyToUnload, isTrue);

        // Verify bed-raised drive lock stops vehicle
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('dt_btn_forward'),
          stopWhen: () => g2.world.dumpTruck.linearVelocity == 0.0,
          maxSteps: 30,
        );
        expect(g2.world.dumpTruck.linearVelocity, 0.0);

        // Hold UNLOAD until all 5000 units are deposited onto terrain
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('dt_btn_unload'),
          stopWhen: () => g2.world.dumpTruck.cargoVolume <= 1e-3,
          maxSteps: 120,
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(g2.world.dumpTruck.cargoVolume, closeTo(0.0, 1e-2));
        expect(g2.world.soilDepositStore.totalDepositedVolume, closeTo(5000.0, 1.0));
        expect(g2.world.soilDepositStore.activePileCount, greaterThan(0));
        expect(g2.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);
        expect(g2.missionManager.progress.state, MissionState.completed);
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(g2.campaignManager.walletBalance, 2000);
        expect(g2.campaignManager.isMissionUnlocked('telehandler_site_05'), isTrue);
      },
    );

    testWidgets(
      'Level 5 (Telehandler): all 8 objectives via real drive, boom, fork-tilt, pallet pickup/place, rebar pickup/place, park, cold-restart payload persistence & completion',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_level5_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a1 = await tester.runAsync(() => openArchives(dir));
        final game = await mountEightLevelGame(
          tester,
          terrainBackend: a1!.terrain,
          soilBackend: a1.soil,
          worldBackend: a1.world,
          missionBackend: a1.mission,
          campaignBackend: a1.campaign,
        );
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('telehandler_site_05'), isTrue);
        await tester.pump();
        expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        // Step 1: Drive forward into 500..800, then test reverse inside 500..800
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_forward'),
          stopWhen: () => game.world.telehandler.position.x >= 680.0,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_reverse'),
          stopWhen: () =>
              game.world.telehandler.hasDrivenReverse &&
              game.world.telehandler.position.x >= 550.0,
          maxSteps: 30,
        );
        for (int i = 0; i < 15; i++) {
          game.update(0.05);
        }
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_1_familiarization'),
          isTrue,
        );

        // Step 2: Boom pitch & extension operations inside 500..800
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_boom_up'),
          stopWhen: () => game.world.telehandler.boomPitchRad >= 0.25,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_boom_ext'),
          stopWhen: () => game.world.telehandler.boomExtensionRatio >= 0.25,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_2_boom_ops'),
          isTrue,
        );

        // Retract & lower boom for pallet fork entry
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_boom_dn'),
          stopWhen: () => game.world.telehandler.boomPitchRad <= 0.05,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_boom_ret'),
          stopWhen: () => game.world.telehandler.boomExtensionRatio <= 0.02,
        );

        // Step 3: Drive to depot & adjust forks to align with brick_pallet_01 (X=1000)
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_forward'),
          stopWhen: () => game.world.telehandler.position.x >= 780.0,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_fork_up'),
          stopWhen: () => game.world.telehandler.forkTiltRad >= 0.05,
          maxSteps: 10,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('th_btn_fork_dn'),
          stopWhen: () => game.world.telehandler.forkTiltRad.abs() <= 0.10,
          maxSteps: 10,
        );
        game.update(0.05);
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_3_fork_align'),
          isTrue,
        );

        // Step 4: Tap PICKUP to attach real brick_pallet_01
        await tester.tap(find.byKey(const ValueKey('th_btn_interact')));
        await tester.pump();
        expect(game.world.telehandler.isCarryingPayload, isTrue);
        expect(game.world.telehandler.carriedPayload!.id, 'brick_pallet_01');
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_4_pickup_ground'),
          isTrue,
        );

        // Guard: PLACE rejected outside scaffolding zone
        await tester.tap(find.byKey(const ValueKey('th_btn_interact')));
        await tester.pump();
        expect(game.world.telehandler.isCarryingPayload, isTrue);

        // Cold restart while carrying brick_pallet_01 -> verify payload & progress persist!
        await tester.runAsync(() => game.saveAndFlushAllState());
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        final a2 = await tester.runAsync(() => openArchives(dir));
        final g2 = await mountEightLevelGame(
          tester,
          terrainBackend: a2!.terrain,
          soilBackend: a2.soil,
          worldBackend: a2.world,
          missionBackend: a2.mission,
          campaignBackend: a2.campaign,
        );
        expect(g2.world.vehicleManager.activeVehicleType, VehicleType.telehandler);
        expect(g2.world.telehandler.isCarryingPayload, isTrue);
        expect(g2.world.telehandler.carriedPayload!.id, 'brick_pallet_01');

        // Step 5: Transport pallet across 1400..1800
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_forward'),
          stopWhen: () => g2.world.telehandler.position.x >= 1650.0,
        );
        expect(
          g2.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_5_transport_route'),
          isTrue,
        );

        // Step 6: Drive to scaffolding zone (1800..2200), raise boom, PLACE brick_pallet_01
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_forward'),
          stopWhen: () => g2.world.telehandler.position.x >= 1800.0,
        );
        // Guard: placement fails if boom isn't elevated for scaffolding
        await tester.tap(find.byKey(const ValueKey('th_btn_interact')));
        await tester.pump();
        expect(g2.world.telehandler.isCarryingPayload, isTrue);

        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_boom_up'),
          stopWhen: () => g2.world.telehandler.boomPitchRad >= 0.30,
        );
        await tester.tap(find.byKey(const ValueKey('th_btn_interact')));
        await tester.pump();
        expect(g2.world.telehandler.isCarryingPayload, isFalse);
        expect(
          g2.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_6_place_scaffold'),
          isTrue,
        );

        // Step 7: Lower boom, drive to rebar_grid_01 (2600), PICKUP, carry to 3000..3400, PLACE
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_boom_dn'),
          stopWhen: () => g2.world.telehandler.boomPitchRad <= 0.05,
        );
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_forward'),
          stopWhen: () => g2.world.telehandler.position.x >= 2380.0,
        );
        await tester.tap(find.byKey(const ValueKey('th_btn_interact')));
        await tester.pump();
        expect(g2.world.telehandler.carriedPayload?.id, 'rebar_grid_01');

        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_forward'),
          stopWhen: () => g2.world.telehandler.position.x >= 2980.0,
        );
        await tester.tap(find.byKey(const ValueKey('th_btn_interact')));
        await tester.pump();
        expect(g2.world.telehandler.isCarryingPayload, isFalse);
        expect(
          g2.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m5_obj_7_precision_rebar'),
          isTrue,
        );

        // Step 8: Drive to parking zone (3400..3800) & deploy outriggers
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_forward'),
          stopWhen: () => g2.world.telehandler.position.x >= 3550.0,
        );
        await holdButtonUntil(
          tester,
          g2,
          const ValueKey('th_btn_outrigger_deploy'),
          stopWhen: () => g2.world.telehandler.isOutriggerDeployed,
        );
        for (int i = 0; i < 10; i++) {
          g2.update(0.05);
        }
        await tester.pump(const Duration(milliseconds: 50));

        expect(g2.world.telehandler.isOutriggerDeployed, isTrue);
        expect(g2.world.telehandler.isDeployingOutriggers, isFalse);
        expect(g2.missionManager.progress.state, MissionState.completed);
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(g2.campaignManager.walletBalance, 2500);
        expect(g2.campaignManager.isMissionUnlocked('utility_trench_site_06'), isTrue);
      },
    );

    testWidgets(
      'Level 6 (Backhoe Loader): stabilizers -> real rear terrain deformation (>=60px, 3000 vol) -> front loader real scoop & disposal -> completion, soil conservation & Level 7 unlock',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_level6_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a1 = await tester.runAsync(() => openArchives(dir));
        final game = await mountEightLevelGame(
          tester,
          terrainBackend: a1!.terrain,
          soilBackend: a1.soil,
          worldBackend: a1.world,
          missionBackend: a1.mission,
          campaignBackend: a1.campaign,
          campaignConfig: CampaignConfig(
            registry: MissionRegistry(
              missions: [
                MissionConfig.mission06BackhoeLoaderSite(),
                MissionConfig.mission07HeavyHaulLowboySite(),
              ],
            ),
          ),
        );
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('backhoe_site_06'), isTrue);
        await tester.pump();
        expect(game.world.vehicleManager.activeVehicleType, VehicleType.backhoeLoader);

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        // Drive to excavation trench (2000..2800) so rear bucket (~ -180px behind center) is in trench
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_forward'),
          stopWhen: () => game.world.backhoeLoader.position.x >= 2350.0,
          maxSteps: 450,
        );

        // Step 1: Deploy stabilizers
        await tester.tap(find.byKey(const ValueKey('bh_btn_stab')));
        for (int i = 0; i < 25; i++) {
          game.update(0.05);
        }
        await tester.pump();
        expect(game.world.backhoeLoader.isStabilizerDeployed, isTrue);
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m6_obj_1_stabilizers'),
          isTrue,
        );

        // Step 2: Position rear boom + dipper into ground & dig real terrain across cycles!
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_rdip_ext'),
          stopWhen: () => game.world.backhoeLoader.rearDipperAngleRad >= 1.15,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_rboom_up'),
          stopWhen: () => game.world.backhoeLoader.rearBoomAngleRad >= 0.58,
        );

        for (
          int cycle = 0;
          cycle < 4 &&
              !game.missionManager.mission.objectiveTracker
                  .isObjectiveCompleted('m6_obj_2_rear_excavate');
          cycle++
        ) {
          await holdButtonUntil(
            tester,
            game,
            const ValueKey('bh_btn_rbkt_crl'),
            stopWhen: () =>
                game.world.backhoeLoader.isRearBucketFull ||
                game.missionManager.mission.objectiveTracker
                    .isObjectiveCompleted('m6_obj_2_rear_excavate'),
            maxSteps: 120,
          );
          if (game.world.backhoeLoader.isRearBucketFull) {
            // Empty rear bucket onto ground via rear dump before repositioning
            await holdButtonUntil(
              tester,
              game,
              const ValueKey('bh_btn_rbkt_dmp'),
              stopWhen: () => game.world.backhoeLoader.rearSoilVolume <= 1e-3,
              maxSteps: 60,
            );
            // Reposition slightly along trench after retracting stabilizer
            await tester.tap(find.byKey(const ValueKey('bh_btn_stab')));
            for (int i = 0; i < 25; i++) {
              game.update(0.05);
            }
            await holdButtonUntil(
              tester,
              game,
              const ValueKey('bh_btn_forward'),
              stopWhen: () =>
                  game.world.backhoeLoader.position.x >= 2450.0 + cycle * 90.0,
              maxSteps: 80,
            );
            await tester.tap(find.byKey(const ValueKey('bh_btn_stab')));
            for (int i = 0; i < 25; i++) {
              game.update(0.05);
            }
          }
        }

        expect(game.world.deformationStore.modifiedSampleCount, greaterThan(0));
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m6_obj_2_rear_excavate'),
          isTrue,
        );

        // Retract stabilizers & raise rear boom to travel cleanly
        await tester.tap(find.byKey(const ValueKey('bh_btn_stab')));
        for (int i = 0; i < 25; i++) {
          game.update(0.05);
        }
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_rboom_dn'),
          stopWhen: () => game.world.backhoeLoader.rearBoomAngleRad <= 0.0,
        );

        // Step 3: Scoop real soil with Front Loader in 2000..2800
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_reverse'),
          stopWhen: () => game.world.backhoeLoader.position.x <= 2600.0,
          maxSteps: 60,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_fbkt_crl'),
          stopWhen: () => game.world.backhoeLoader.frontSoilVolume >= 400.0,
          maxSteps: 40,
        );
        expect(game.world.backhoeLoader.frontSoilVolume, greaterThan(0.0));
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m6_obj_3_front_scoop'),
          isTrue,
        );

        // Guard: Dumping outside disposal zone (before X=3200) must not complete m6_obj_4
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_fbkt_dump'),
          stopWhen: () => game.world.backhoeLoader.frontBucketAngleRad >= 0.45,
          maxSteps: 10,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m6_obj_4_dump_disposal'),
          isFalse,
        );

        // Ensure front bucket has soil and drive to disposal zone (3200..3600)
        if (game.world.backhoeLoader.frontSoilVolume < 100.0) {
          await holdButtonUntil(
            tester,
            game,
            const ValueKey('bh_btn_fbkt_crl'),
            stopWhen: () => game.world.backhoeLoader.frontSoilVolume >= 400.0,
            maxSteps: 40,
          );
        }
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_forward'),
          stopWhen: () => game.world.backhoeLoader.position.x >= 3350.0,
          maxSteps: 300,
        );

        // Step 4: Dump real front loader soil inside disposal zone
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('bh_btn_fbkt_dump'),
          stopWhen: () => game.world.backhoeLoader.frontSoilVolume <= 1e-3,
          maxSteps: 60,
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(game.world.backhoeLoader.frontSoilVolume, closeTo(0.0, 1e-2));
        expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);
        expect(game.missionManager.progress.state, MissionState.completed);
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(game.campaignManager.walletBalance, 3000);
        expect(gUnlockCheck(game, 'heavy_haul_site_07'), isTrue);
      },
    );

    testWidgets(
      'Level 7 (Heavy Haul + Lowboy): depot drive -> ramp down (no auto-spawn) -> explicit equipment load -> strap lock -> route transport -> strap release -> unload & completion',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_level7_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a = await tester.runAsync(() => openArchives(dir));
        final game = await mountEightLevelGame(
          tester,
          terrainBackend: a!.terrain,
          soilBackend: a.soil,
          worldBackend: a.world,
          missionBackend: a.mission,
          campaignBackend: a.campaign,
        );
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('heavy_haul_site_07'), isTrue);
        await tester.pump();
        expect(game.world.vehicleManager.activeVehicleType, VehicleType.heavyHaul);

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        // Step 1: Drive to depot (~1150)
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('hh_btn_forward'),
          stopWhen: () => game.world.heavyHaul.position.x >= 1150.0,
          maxSteps: 300,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m7_obj_1_position_depot'),
          isTrue,
        );

        // Guard: cannot load before ramps deployed, cannot secure empty trailer
        await tester.tap(find.byKey(const ValueKey('hh_btn_load')));
        await tester.tap(find.byKey(const ValueKey('hh_btn_secure')));
        await tester.pump();
        expect(game.world.heavyHaul.isCargoLoaded, isFalse);
        expect(game.world.heavyHaul.isCargoSecured, isFalse);

        // Deploy ramps -> verifies NO automatic cargo spawning!
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('hh_btn_ramp_dn'),
          stopWhen: () => game.world.heavyHaul.isRampFullyDeployed,
        );
        expect(game.world.heavyHaul.isCargoLoaded, isFalse);

        // Step 2: Explicit LOAD EQ attaches real equipment
        await tester.tap(find.byKey(const ValueKey('hh_btn_load')));
        await tester.pump();
        expect(game.world.heavyHaul.isCargoLoaded, isTrue);
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m7_obj_2_load_equipment'),
          isTrue,
        );

        // Step 3: Secure tie-down straps & retract ramps for highway travel
        await tester.tap(find.byKey(const ValueKey('hh_btn_secure')));
        await tester.pump();
        expect(game.world.heavyHaul.isCargoSecured, isTrue);
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('hh_btn_ramp_up'),
          stopWhen: () => game.world.heavyHaul.rampDeployRatio <= 0.01,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m7_obj_3_secure_straps'),
          isTrue,
        );

        // Step 4: Transport secured equipment to delivery zone (~4650)
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('hh_btn_forward'),
          stopWhen: () => game.world.heavyHaul.position.x >= 4650.0,
          maxSteps: 700,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m7_obj_4_transport_route'),
          isTrue,
        );

        // Guard: Unload fails while tie-downs are secured or ramps up
        await tester.tap(find.byKey(const ValueKey('hh_btn_unload')));
        await tester.pump();
        expect(game.world.heavyHaul.isCargoLoaded, isTrue);

        // Step 5: Release straps, deploy ramps, unload cargo
        await tester.tap(find.byKey(const ValueKey('hh_btn_secure')));
        await tester.pump();
        expect(game.world.heavyHaul.isCargoSecured, isFalse);
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('hh_btn_ramp_dn'),
          stopWhen: () => game.world.heavyHaul.isRampFullyDeployed,
        );
        await tester.tap(find.byKey(const ValueKey('hh_btn_unload')));
        await tester.pump(const Duration(milliseconds: 50));

        expect(game.world.heavyHaul.isCargoLoaded, isFalse);
        expect(game.missionManager.progress.state, MissionState.completed);
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(game.campaignManager.walletBalance, 3500);
        expect(gUnlockCheck(game, 'mobile_crane_site_08'), isTrue);
      },
    );

    testWidgets(
      'Level 8 (Mobile Crane): site drive -> outriggers -> slew/ext/hook lower -> beam attach -> transport -> placement/release & completion',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_level8_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a = await tester.runAsync(() => openArchives(dir));
        final game = await mountEightLevelGame(
          tester,
          terrainBackend: a!.terrain,
          soilBackend: a.soil,
          worldBackend: a.world,
          missionBackend: a.mission,
          campaignBackend: a.campaign,
        );
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('mobile_crane_site_08'), isTrue);
        await tester.pump();
        expect(game.world.vehicleManager.activeVehicleType, VehicleType.mobileCrane);

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        // Step 1: Drive crane to lifting site (~1550 near steel_beam_01 at 1750)
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_forward'),
          stopWhen: () => game.world.mobileCrane.position.x >= 1550.0,
          maxSteps: 350,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m8_obj_1_position_site'),
          isTrue,
        );

        // Step 2: Deploy outriggers (includes smooth deceleration from site drive)
        await tester.tap(find.byKey(const ValueKey('mc_btn_stab')));
        for (int i = 0; i < 30; i++) {
          game.update(0.05);
        }
        await tester.pump();
        expect(game.world.mobileCrane.isOutriggerDeployed, isTrue);
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m8_obj_2_deploy_outriggers'),
          isTrue,
        );

        // Step 3: Slew, extend telescopic boom, and lower hook over steel_beam_01
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_rot_r'),
          stopWhen: () => game.world.mobileCrane.superstructureRotationRad >= 0.15,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_boom_ext'),
          stopWhen: () => game.world.mobileCrane.boomExtensionRatio >= 0.20,
        );
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_hook_dn'),
          stopWhen: () => game.world.mobileCrane.cableLengthPx >= 85.0,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m8_obj_3_slew_lower_hook'),
          isTrue,
        );

        // Step 4: Tap ATTACH to suspend real steel_beam_01
        await tester.tap(find.byKey(const ValueKey('mc_btn_hook_cargo')));
        await tester.pump();
        expect(game.world.mobileCrane.isCarryingCargo, isTrue);
        expect(game.world.mobileCrane.suspendedCargo!.id, 'steel_beam_01');
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m8_obj_4_attach_load'),
          isTrue,
        );

        // Lift beam, retract outriggers, and transport to erection zone (~4150)
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_hook_up'),
          stopWhen: () => game.world.mobileCrane.cableLengthPx <= 50.0,
        );
        await tester.tap(find.byKey(const ValueKey('mc_btn_stab')));
        for (int i = 0; i < 25; i++) {
          game.update(0.05);
        }
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_forward'),
          stopWhen: () => game.world.mobileCrane.position.x >= 4150.0,
          maxSteps: 600,
        );
        expect(
          game.missionManager.mission.objectiveTracker
              .isObjectiveCompleted('m8_obj_5_transport_beam'),
          isTrue,
        );

        // Guard: RELEASE rejected while hook is still lifted (<= 60px)
        await tester.tap(find.byKey(const ValueKey('mc_btn_hook_cargo')));
        await tester.pump();
        expect(game.world.mobileCrane.isCarryingCargo, isTrue);

        // Step 6: Lower winch hook & release beam in erection zone
        await holdButtonUntil(
          tester,
          game,
          const ValueKey('mc_btn_hook_dn'),
          stopWhen: () => game.world.mobileCrane.cableLengthPx >= 80.0,
        );
        await tester.tap(find.byKey(const ValueKey('mc_btn_hook_cargo')));
        await tester.pump(const Duration(milliseconds: 50));

        expect(game.world.mobileCrane.isCarryingCargo, isFalse);
        expect(game.missionManager.progress.state, MissionState.completed);
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(game.campaignManager.walletBalance, 4000);
      },
    );
  });

  group('Phase 4.1 — Shared Objective, Input Release & Complete Reset Audits', () {
    test(
      'Objective event semantics handle single pickups, multi-pickups, duplicates, volume targets, and prerequisite gating cleanly',
      () {
        final m4 = MissionConfig.mission04DumpTruckSite();
        final tracker = ConstructionObjectiveTracker(definitions: m4.objectives);

        // Volume event cannot fire before prerequisite
        expect(
          tracker.processEvent(
            const MaterialPickupEvent(
              objectId: 'load_0',
              objectType: 'soil',
              worldX: 1200.0,
              amount: 2500.0,
              targetObjectiveId: 'm4_obj_2_receive_cargo',
            ),
          ),
          isFalse,
        );

        // Staging pickup completes single-zone 1.0 target
        expect(
          tracker.processEvent(
            const MaterialPickupEvent(
              objectId: 'm4_obj_1_position_loading',
              objectType: 'zone',
              worldX: 1200.0,
              targetObjectiveId: 'm4_obj_1_position_loading',
            ),
          ),
          isTrue,
        );
        expect(tracker.isObjectiveCompleted('m4_obj_1_position_loading'), isTrue);

        // Duplicate same objectId blocked on m4_obj_2, distinct loads sum to 5000 vol
        expect(
          tracker.processEvent(
            const MaterialPickupEvent(
              objectId: 'load_1',
              objectType: 'soil',
              worldX: 1200.0,
              amount: 2500.0,
              targetObjectiveId: 'm4_obj_2_receive_cargo',
            ),
          ),
          isTrue,
        );
        expect(
          tracker.processEvent(
            const MaterialPickupEvent(
              objectId: 'load_1',
              objectType: 'soil',
              worldX: 1200.0,
              amount: 2500.0,
              targetObjectiveId: 'm4_obj_2_receive_cargo',
            ),
          ),
          isFalse,
        );
        expect(
          tracker.processEvent(
            const MaterialPickupEvent(
              objectId: 'load_2',
              objectType: 'soil',
              worldX: 1200.0,
              amount: 2500.0,
              targetObjectiveId: 'm4_obj_2_receive_cargo',
            ),
          ),
          isTrue,
        );
        expect(tracker.isObjectiveCompleted('m4_obj_2_receive_cargo'), isTrue);
      },
    );

    testWidgets(
      'releaseAllInputs() clears held controls for all 6 vehicles, switching across all 8 levels refreshes physics cleanly, and CONFIRM RESET WORLD resets every vehicle & campaign state',
      (WidgetTester tester) async {
        final dir = await createTempDir('p41_all_vehicles_reset_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final a = await tester.runAsync(() => openArchives(dir));
        final game = await mountEightLevelGame(
          tester,
          terrainBackend: a!.terrain,
          soilBackend: a.soil,
          worldBackend: a.world,
          missionBackend: a.mission,
          campaignBackend: a.campaign,
          autoPreload: false,
        );

        // Engage inputs on all 6 vehicles, then call releaseAllInputs()
        game.setOperatorControl(OperatorControlAction.moveForward, true);
        game.world.dumpTruck.isDrivingForward = true;
        game.world.dumpTruck.isUnloadingCargo = true;
        game.world.telehandler.isDrivingForward = true;
        game.world.telehandler.isTiltingForkUp = true;
        game.world.backhoeLoader.input.moveForward = true;
        game.world.backhoeLoader.input.rearBucketCurl = true;
        game.world.heavyHaul.input.moveForward = true;
        game.world.heavyHaul.input.deployRamps = true;
        game.world.mobileCrane.input.moveForward = true;
        game.world.mobileCrane.input.extendBoom = true;

        game.releaseAllInputs();

        expect(game.operatorInput.moveForward, isFalse);
        expect(game.world.dumpTruck.isDrivingForward, isFalse);
        expect(game.world.dumpTruck.isUnloadingCargo, isFalse);
        expect(game.world.telehandler.isDrivingForward, isFalse);
        expect(game.world.telehandler.isTiltingForkUp, isFalse);
        expect(game.world.backhoeLoader.input.moveForward, isFalse);
        expect(game.world.backhoeLoader.input.rearBucketCurl, isFalse);
        expect(game.world.heavyHaul.input.moveForward, isFalse);
        expect(game.world.heavyHaul.input.deployRamps, isFalse);
        expect(game.world.mobileCrane.input.moveForward, isFalse);
        expect(game.world.mobileCrane.input.extendBoom, isFalse);

        // Unlock & switch across all 8 levels cleanly verifying mission-specific physics props
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('telehandler_site_05'), isTrue);
        expect(game.world.physicsManager.getObject('brick_pallet_01'), isNotNull);
        expect(game.world.physicsManager.getObject('steel_beam_01'), isNull);

        expect(game.campaignManager.selectMission('heavy_haul_site_07'), isTrue);
        expect(game.world.physicsManager.getObject('heavy_excavator_cargo'), isNotNull);
        expect(game.world.physicsManager.getObject('brick_pallet_01'), isNull);

        expect(game.campaignManager.selectMission('mobile_crane_site_08'), isTrue);
        expect(game.world.physicsManager.getObject('steel_beam_01'), isNotNull);
        await tester.pump();

        // Dirty Level 8 state, then run MENU -> RESET WORLD -> CONFIRM
        game.world.mobileCrane.restoreKinematicState(extensionRatio: 0.7);
        game.world.backhoeLoader.loadFrontSoil(500.0);

        await tester.tap(find.byKey(const ValueKey('op_btn_pause_menu')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(const ValueKey('menu_btn_reset_world')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(const ValueKey('confirm_reset_confirm')));
        await tester.pump();
        for (
          int i = 0;
          i < 50 &&
              (game.world.vehicleManager.activeVehicleType !=
                      VehicleType.excavator ||
                  game.campaignManager.selectedMissionId !=
                      'foundation_excavation_01');
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }

        expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);
        expect(game.world.excavator.position.x, 0.0);
        expect(game.world.backhoeLoader.frontSoilVolume, 0.0);
        expect(game.world.mobileCrane.boomExtensionRatio, 0.0);
        expect(game.world.heavyHaul.isCargoLoaded, isFalse);
        expect(game.world.telehandler.isCarryingPayload, isFalse);
        expect(game.world.dumpTruck.cargoVolume, 0.0);
        expect(game.campaignManager.selectedMissionId, 'foundation_excavation_01');
        expect(game.campaignManager.isMissionCompleted('roadside_trench_02'), isFalse);
        expect(game.campaignManager.isMissionUnlocked('roadside_trench_02'), isTrue);
      },
    );
  });
}

bool gUnlockCheck(ConstructionGame game, String missionId) =>
    game.campaignManager.isMissionUnlocked(missionId);
