import 'dart:convert';
import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_archive.dart';
import 'package:construction_simulator/game/missions/campaign_config.dart';
import 'package:construction_simulator/game/missions/campaign_state.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/player_wallet.dart';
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
    stickAngleDeg: 40.0,
    bucketAngleDeg: -60.0,
  );

  const dumpingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: -15.0,
    stickAngleDeg: 68.0,
    bucketAngleDeg: 100.0,
  );

  /// Compact test-friendly volumes so full 3-mission campaign + replays complete fast
  /// while exercising genuine terrain digs, bucket transfers, disposal zones, and soil conservation.
  CampaignConfig createCompactCampaignConfig() => CampaignConfig(
    registry: MissionRegistry(
      missions: const [
        MissionConfig(
          missionId: 'foundation_excavation_01',
          missionNumber: 1,
          title: 'MISSION 01 — FOUNDATION EXCAVATION',
          shortTitle: 'MISSION 01 — FOUNDATION',
          objectiveSummary: 'Mission 01 test',
          excavationZone: ExcavationZoneConfig(
            minX: 280.0,
            maxX: 980.0,
            targetDepthPx: 30.0,
          ),
          disposalZone: DisposalZoneConfig(minX: 1180.0, maxX: 1680.0),
          requiredVolume: 350.0,
          rewardCoins: 500,
          startingExcavatorX: 0.0,
        ),
        MissionConfig(
          missionId: 'roadside_trench_02',
          missionNumber: 2,
          title: 'MISSION 02 — ROADSIDE TRENCH',
          shortTitle: 'MISSION 02 — TRENCH',
          objectiveSummary: 'Mission 02 test',
          excavationZone: ExcavationZoneConfig(
            minX: 1900.0,
            maxX: 3100.0,
            targetDepthPx: 25.0,
          ),
          disposalZone: DisposalZoneConfig(minX: 3200.0, maxX: 3600.0),
          requiredVolume: 450.0,
          rewardCoins: 750,
          startingExcavatorX: 1780.0,
        ),
        MissionConfig(
          missionId: 'construction_clearance_03',
          missionNumber: 3,
          title: 'MISSION 03 — CONSTRUCTION SITE CLEARANCE',
          shortTitle: 'MISSION 03 — CLEARANCE',
          objectiveSummary: 'Mission 03 test',
          excavationZone: ExcavationZoneConfig(
            minX: 3700.0,
            maxX: 4900.0,
            targetDepthPx: 35.0,
          ),
          disposalZone: DisposalZoneConfig(minX: 5100.0, maxX: 5650.0),
          requiredVolume: 550.0,
          rewardCoins: 1200,
          startingExcavatorX: 3620.0,
        ),
      ],
    ),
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

  Future<ConstructionGame> mountCampaignGame(
    WidgetTester tester, {
    required LocalFileTerrainRegionArchive terrainBackend,
    required LocalFileSoilStateArchive soilBackend,
    required LocalFileWorldStateArchive worldBackend,
    required LocalFileMissionArchive missionBackend,
    required LocalFileCampaignArchive campaignBackend,
    CampaignConfig? campaignConfig,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;

    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      terrainArchiveBackend: terrainBackend,
      soilStateArchiveBackend: soilBackend,
      worldStateArchiveBackend: worldBackend,
      missionArchiveBackend: missionBackend,
      campaignArchiveBackend: campaignBackend,
      campaignConfig: campaignConfig,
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

  /// Exercises genuine terrain digging inside current mission's pit & dumping
  /// inside current mission's disposal zone until completion (with safety bound).
  void playCurrentMissionToCompletion(
    ConstructionGame game, {
    double? pitOffsetFromZoneMin,
  }) {
    final cfg = game.missionManager.config;
    final ex = game.world.excavator;
    double pitX = cfg.excavationZone.minX + (pitOffsetFromZoneMin ?? 60.0);

    for (
      int cycle = 0;
      cycle < 10 &&
          game.missionManager.progress.state != MissionState.completed;
      cycle++
    ) {
      ex.position.x = pitX;
      ex.updatePose(diggingPose);
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 60 && !ex.bucketSoil.isFull; i++) {
        game.update(0.03);
      }
      game.setOperatorControl(OperatorControlAction.dig, false);

      ex.position.x = cfg.disposalZone.centerX - 100.0;
      ex.updatePose(dumpingPose);
      game.setOperatorControl(OperatorControlAction.dump, true);
      for (int i = 0; i < 80 && ex.bucketSoil.hasSoil; i++) {
        game.update(0.03);
      }
      game.setOperatorControl(OperatorControlAction.dump, false);

      pitX += 80.0;
      if (pitX > cfg.excavationZone.maxX - 180.0) {
        pitX = cfg.excavationZone.minX + 60.0;
      }
    }
  }

  group('Stage 15.5 Mission Progression, Selection, Wallet & Replay Tests', () {
    test(
      'Default campaign mission registry defines balanced distinct world zones and sequential unlock metadata',
      () {
        final cfg = CampaignConfig();
        expect(cfg.totalMissions, 3);

        final m1 = cfg.registry.findById('foundation_excavation_01')!;
        final m2 = cfg.registry.findById('roadside_trench_02')!;
        final m3 = cfg.registry.findById('construction_clearance_03')!;

        expect(m1.excavationZone.minX, 280.0);
        expect(m1.excavationZone.maxX, 980.0);
        expect(m1.disposalZone.minX, 1180.0);
        expect(m1.disposalZone.maxX, 1680.0);
        expect(m1.requiredDepthPx, 70.0);
        expect(m1.requiredVolume, 7000.0);
        expect(m1.rewardCoins, 500);

        expect(m2.excavationZone.minX, 1900.0);
        expect(m2.excavationZone.maxX, 3100.0);
        expect(m2.disposalZone.minX, 3200.0);
        expect(m2.disposalZone.maxX, 3600.0);
        expect(m2.requiredDepthPx, 55.0);
        expect(m2.requiredVolume, 10000.0);
        expect(m2.rewardCoins, 750);

        expect(m3.excavationZone.minX, 3700.0);
        expect(m3.excavationZone.maxX, 4900.0);
        expect(m3.disposalZone.minX, 5100.0);
        expect(m3.disposalZone.maxX, 5650.0);
        // Calibrated within verified 80.72px max mechanical excavator bucket depth reach
        expect(m3.requiredDepthPx, lessThan(80.72));
        expect(m3.requiredDepthPx, greaterThan(m1.requiredDepthPx));
        expect(m3.requiredVolume, 15000.0);
        expect(m3.rewardCoins, 1200);

        // Zones never overlap across missions
        expect(m1.disposalZone.maxX, lessThan(m2.excavationZone.minX));
        expect(m2.disposalZone.maxX, lessThan(m3.excavationZone.minX));
        expect(
          cfg.registry.unlockRequirementLabel('roadside_trench_02'),
          'Complete Mission 01 to unlock.',
        );
        expect(
          cfg.registry.unlockRequirementLabel('construction_clearance_03'),
          'Complete Mission 02 to unlock.',
        );
      },
    );

    testWidgets(
      'Sequential unlocks, locked mission rejection, 3-mission progression, wallet single-reward, replay & best results, cold restarts, and soil conservation',
      (WidgetTester tester) async {
        final dir = await createTempDir('s155_progression_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final compactCfg = createCompactCampaignConfig();
        final a1 = await tester.runAsync(() => openArchives(dir));
        final g1 = await mountCampaignGame(
          tester,
          terrainBackend: a1!.terrain,
          soilBackend: a1.soil,
          worldBackend: a1.world,
          missionBackend: a1.mission,
          campaignBackend: a1.campaign,
          campaignConfig: compactCfg,
        );

        // 1-4. Fresh campaign unlocks Mission 01 only; Missions 02 & 03 locked & cannot start
        expect(g1.campaignManager.walletBalance, 0);
        expect(
          g1.campaignManager.isMissionUnlocked('foundation_excavation_01'),
          isTrue,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isFalse,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isFalse,
        );
        expect(g1.campaignManager.selectMission('roadside_trench_02'), isFalse);
        expect(
          g1.campaignManager.selectMission('construction_clearance_03'),
          isFalse,
        );
        expect(
          g1.campaignManager.selectedMissionId,
          'foundation_excavation_01',
        );

        // Open Mission Selection UI and verify cards & locked state visually
        await tester.tap(
          find.byKey(const ValueKey('mission_btn_briefing_select')),
        );
        await tester.pump();
        expect(find.text('SITE OPERATIONS CAMPAIGN'), findsOneWidget);
        expect(find.text('0 / 3 COMPLETED'), findsOneWidget);
        expect(find.text('Complete Mission 01 to unlock.'), findsOneWidget);
        expect(find.text('Complete Mission 02 to unlock.'), findsOneWidget);
        // Tapping locked Mission 02 button has no effect
        await tester.tap(
          find.byKey(const ValueKey('mission_card_btn_roadside_trench_02')),
        );
        await tester.pump();
        expect(
          g1.campaignManager.selectedMissionId,
          'foundation_excavation_01',
        );

        // Select Mission 01 from card & start Mission 01
        await tester.tap(
          find.byKey(
            const ValueKey('mission_card_btn_foundation_excavation_01'),
          ),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        expect(g1.missionManager.progress.state, MissionState.active);

        // 5. Complete Mission 01 -> awards 500 coins once & unlocks Mission 02
        playCurrentMissionToCompletion(g1);
        await tester.pump(const Duration(milliseconds: 50));

        expect(g1.missionManager.progress.state, MissionState.completed);
        expect(g1.campaignManager.walletBalance, 500);
        expect(
          g1.campaignManager.isMissionCompleted('foundation_excavation_01'),
          isTrue,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isTrue,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isFalse,
        );
        expect(
          g1.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        final m1Best = g1.campaignManager
            .entryFor('foundation_excavation_01')
            .bestResult;
        expect(m1Best.completed, isTrue);
        expect(m1Best.maxDepthPx, greaterThanOrEqualTo(30.0));
        expect(m1Best.disposedVolume, greaterThanOrEqualTo(350.0));

        // Duplicate transaction ID directly in wallet cannot duplicate coins
        expect(
          g1.campaignManager.wallet.grantReward(
            transactionId: PlayerWallet.firstCompletionTransactionId(
              'foundation_excavation_01',
            ),
            missionId: 'foundation_excavation_01',
            amount: 500,
            worldGeneration: 1,
          ),
          isFalse,
        );
        expect(g1.campaignManager.walletBalance, 500);

        // 6. Select & complete Mission 02 -> opens briefing, moves to staging X 1780, unlocks Mission 03
        await tester.tap(
          find.byKey(const ValueKey('mission_btn_completed_select')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('mission_card_btn_roadside_trench_02')),
        );
        await tester.pump();

        expect(g1.campaignManager.selectedMissionId, 'roadside_trench_02');
        expect(g1.world.excavator.position.x, closeTo(1780.0, 1e-4));
        expect(g1.missionManager.config.excavationZone.minX, 1900.0);
        expect(g1.missionManager.config.disposalZone.minX, 3200.0);
        expect(g1.missionManager.progress.excavatedVolume, 0.0);
        expect(g1.missionManager.progress.disposedVolume, 0.0);
        // Preserves Mission 01's existing terrain & soil piles
        expect(g1.world.soilDepositStore.activePileCount, greaterThan(0));
        expect(g1.world.deformationStore.modifiedSampleCount, greaterThan(0));

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        playCurrentMissionToCompletion(g1);
        await tester.pump(const Duration(milliseconds: 50));

        expect(g1.missionManager.progress.state, MissionState.completed);
        expect(g1.campaignManager.walletBalance, 1250); // 500 + 750
        expect(
          g1.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isTrue,
        );
        expect(
          g1.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        // 7-8 & 17-18. Replay Mission 01 -> preserves M1/M2 completion, unlocks remain, NO duplicate reward, replayCount=1
        await tester.tap(
          find.byKey(const ValueKey('mission_btn_completed_select')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(
            const ValueKey('mission_card_btn_foundation_excavation_01'),
          ),
        );
        await tester.pump();
        expect(find.text('REPLAY (CLAIMED)'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        expect(
          g1.campaignManager.isMissionCompleted('foundation_excavation_01'),
          isTrue,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isTrue,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isTrue,
        );
        expect(
          g1.campaignManager.entryFor('foundation_excavation_01').replayCount,
          1,
        );

        playCurrentMissionToCompletion(g1, pitOffsetFromZoneMin: 220.0);
        await tester.pump(const Duration(milliseconds: 50));

        expect(g1.missionManager.progress.state, MissionState.completed);
        expect(g1.campaignManager.walletBalance, 1250); // Zero duplicate coins!
        expect(
          g1.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        // 9. Select Mission 03, start, and flush BEFORE completing, then test Cold Restart mid-Mission 03!
        await tester.tap(
          find.byKey(const ValueKey('mission_btn_completed_select')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(
            const ValueKey('mission_card_btn_construction_clearance_03'),
          ),
        );
        await tester.pump();
        expect(
          g1.campaignManager.selectedMissionId,
          'construction_clearance_03',
        );
        expect(g1.world.excavator.position.x, closeTo(3620.0, 1e-4));
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();

        await tester.runAsync(() async {
          await g1.saveAndFlushAllState();
          g1.onDispose();
        });

        // 10-13. Cold Restart restores selected Mission 03, wallet 1250, replay count 1, best result & transactions!
        final a2 = await tester.runAsync(() => openArchives(dir));
        expect(a2!.campaign.hasSavedState, isTrue);
        final g2 = await mountCampaignGame(
          tester,
          terrainBackend: a2.terrain,
          soilBackend: a2.soil,
          worldBackend: a2.world,
          missionBackend: a2.mission,
          campaignBackend: a2.campaign,
          campaignConfig: compactCfg,
        );

        expect(
          g2.campaignManager.selectedMissionId,
          'construction_clearance_03',
        );
        expect(g2.missionManager.progress.state, MissionState.active);
        expect(g2.campaignManager.walletBalance, 1250);
        expect(g2.campaignManager.wallet.transactionCount, 2);
        expect(
          g2.campaignManager.entryFor('foundation_excavation_01').replayCount,
          1,
        );
        expect(
          g2.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isTrue,
        );

        // Complete Mission 03 -> wallet reaches 2450 (500 + 750 + 1200) once!
        playCurrentMissionToCompletion(g2);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g2.campaignManager.walletBalance, 2450);
        expect(g2.campaignManager.completedMissionCount, 3);
        expect(
          g2.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        await tester.runAsync(() async {
          await g2.saveAndFlushAllState();
          g2.onDispose();
        });

        // Cold restart after finishing all 3 -> wallet 2450, cannot duplicate M3 reward
        final a3 = await tester.runAsync(() => openArchives(dir));
        final g3 = await mountCampaignGame(
          tester,
          terrainBackend: a3!.terrain,
          soilBackend: a3.soil,
          worldBackend: a3.world,
          missionBackend: a3.mission,
          campaignBackend: a3.campaign,
          campaignConfig: compactCfg,
        );
        expect(g3.campaignManager.walletBalance, 2450);
        expect(g3.campaignManager.completedMissionCount, 3);
        expect(
          g3.campaignManager.wallet.grantReward(
            transactionId: PlayerWallet.firstCompletionTransactionId(
              'construction_clearance_03',
            ),
            missionId: 'construction_clearance_03',
            amount: 1200,
            worldGeneration: a3.world.activeGeneration,
          ),
          isFalse,
        );
        expect(g3.campaignManager.walletBalance, 2450);
      },
    );

    testWidgets(
      'RESET WORLD clears campaign, locks Missions 02 & 03, resets coins & transactions; crash mid-reset purges old campaign',
      (WidgetTester tester) async {
        final dir = await createTempDir('s155_reset_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final compactCfg = createCompactCampaignConfig();
        final a1 = await tester.runAsync(() => openArchives(dir));
        final g1 = await mountCampaignGame(
          tester,
          terrainBackend: a1!.terrain,
          soilBackend: a1.soil,
          worldBackend: a1.world,
          missionBackend: a1.mission,
          campaignBackend: a1.campaign,
          campaignConfig: compactCfg,
        );

        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        playCurrentMissionToCompletion(g1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g1.campaignManager.walletBalance, 500);
        expect(
          g1.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isTrue,
        );

        // Arm RESET preserves campaign state & coins
        await tester.tap(find.byKey(const ValueKey('mission_btn_continue')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('op_btn_reset_pose')));
        await tester.pump();
        expect(g1.campaignManager.walletBalance, 500);

        await tester.runAsync(() => g1.saveAndFlushAllState());
        expect(a1.campaign.stateFile.existsSync(), isTrue);

        // MENU -> RESET WORLD -> CONFIRM resets campaign & wallet
        await tester.tap(find.byKey(const ValueKey('op_btn_pause_menu')));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const ValueKey('menu_btn_reset_world')));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const ValueKey('confirm_reset_confirm')));
        for (int i = 0; i < 40 && g1.campaignManager.walletBalance != 0; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(milliseconds: 200));

        expect(g1.campaignManager.walletBalance, 0);
        expect(g1.campaignManager.wallet.transactionCount, 0);
        expect(g1.campaignManager.completedMissionCount, 0);
        expect(
          g1.campaignManager.selectedMissionId,
          'foundation_excavation_01',
        );
        expect(
          g1.campaignManager.isMissionUnlocked('foundation_excavation_01'),
          isTrue,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isFalse,
        );
        expect(
          g1.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isFalse,
        );
        expect(a1.campaign.stateFile.existsSync(), isFalse);

        // Complete M1 again after reset and simulate interrupted RESET WORLD crash!
        await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
        await tester.pump();
        playCurrentMissionToCompletion(g1);
        await tester.pump(const Duration(milliseconds: 50));
        expect(g1.campaignManager.walletBalance, 500);

        await tester.runAsync(() async {
          await g1.saveAndFlushAllState();
          final staged = await a1.world.beginResetTransaction();
          expect(staged, isTrue);
          g1.onDispose();
        });
        expect(a1.campaign.stateFile.existsSync(), isTrue);

        final a2 = await tester.runAsync(() => openArchives(dir));
        expect(a2!.world.requiresResetRecovery, isTrue);
        final g2 = await mountCampaignGame(
          tester,
          terrainBackend: a2.terrain,
          soilBackend: a2.soil,
          worldBackend: a2.world,
          missionBackend: a2.mission,
          campaignBackend: a2.campaign,
          campaignConfig: compactCfg,
        );

        expect(g2.campaignManager.walletBalance, 0);
        expect(g2.campaignManager.completedMissionCount, 0);
        expect(
          g2.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isFalse,
        );
        expect(a2.campaign.stateFile.existsSync(), isFalse);
      },
    );

    testWidgets(
      'Legacy Stage 15.4 Mission 01 save migrates cleanly into Stage 15.5 campaign preserving completion, 500 coins, and Mission 02 unlock',
      (WidgetTester tester) async {
        final dir = await createTempDir('s155_migrate_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Seed disk with ONLY legacy Stage 15.4 mission_state.json (no campaign_state.json!)
        final mArchive = LocalFileMissionArchive(directory: dir);
        await tester.runAsync(() async {
          await mArchive.initialize();
          mArchive.queueSave(
            const MissionSnapshot(
              worldGeneration: 1,
              missionId: 'foundation_excavation_01',
              state: MissionState.completed,
              missionStarted: true,
              excavatedVolume: 7450.0,
              maxDepthAchievedPx: 74.0,
              creditedBucketSoilVolume: 0.0,
              disposedVolume: 7450.0,
              rewardClaimed: true,
              coinsAwarded: 500,
            ),
          );
          await mArchive.flushPending();
        });

        final a = await tester.runAsync(() => openArchives(dir));
        expect(a!.mission.hasSavedState, isTrue);
        expect(a.campaign.hasSavedState, isFalse);

        final g = await mountCampaignGame(
          tester,
          terrainBackend: a.terrain,
          soilBackend: a.soil,
          worldBackend: a.world,
          missionBackend: a.mission,
          campaignBackend: a.campaign,
        );

        expect(
          g.campaignManager.isMissionCompleted('foundation_excavation_01'),
          isTrue,
        );
        expect(
          g.campaignManager.isMissionUnlocked('roadside_trench_02'),
          isTrue,
        );
        expect(
          g.campaignManager.isMissionUnlocked('construction_clearance_03'),
          isFalse,
        );
        expect(g.campaignManager.walletBalance, 500);
        expect(
          g.campaignManager
              .entryFor('foundation_excavation_01')
              .bestResult
              .maxDepthPx,
          closeTo(74.0, 1e-4),
        );
        expect(
          g.campaignManager.wallet.hasClaimedMissionReward(
            'foundation_excavation_01',
          ),
          isTrue,
        );
      },
    );

    test(
      'Corrupted campaign archive recovers cleanly and rejects invalid currency/tampering/stale generation',
      () async {
        final dir = await createTempDir('s155_corrupt_');
        addTearDown(() => safeDeleteDir(dir));

        final file = File(
          '${dir.path}${Platform.pathSeparator}campaign_state.json',
        );

        // 1. Malformed JSON
        await file.writeAsString('{corrupt campaign json', flush: true);
        final a1 = LocalFileCampaignArchive(directory: dir);
        await a1.initialize();
        expect(a1.corruptedCount, 1);
        expect(a1.hasSavedState, isFalse);

        // 2. Checksum tampered (inflated wallet balance)
        final valid = CampaignSnapshot(
          worldGeneration: 2,
          campaignId: 'main_campaign_01',
          selectedMissionId: 'foundation_excavation_01',
          walletBalance: 500,
          transactions: const [
            RewardTransaction(
              transactionId: 'first_complete:foundation_excavation_01',
              missionId: 'foundation_excavation_01',
              amount: 500,
              worldGeneration: 2,
            ),
          ],
          entries: [
            MissionCampaignEntry.initial(
              missionId: 'foundation_excavation_01',
              unlocked: true,
            ),
          ],
          activeAttempt: const MissionSnapshot(
            worldGeneration: 2,
            missionId: 'foundation_excavation_01',
            state: MissionState.briefing,
            missionStarted: false,
            excavatedVolume: 0.0,
            maxDepthAchievedPx: 0.0,
            creditedBucketSoilVolume: 0.0,
            disposedVolume: 0.0,
            rewardClaimed: false,
            coinsAwarded: 0,
          ),
        );
        final map = jsonDecode(valid.encodeJson()) as Map<String, dynamic>;
        (map['wallet'] as Map<String, dynamic>)['balance'] = 999999;
        await file.writeAsString(jsonEncode(map), flush: true);

        final a2 = LocalFileCampaignArchive(directory: dir);
        await a2.initialize();
        expect(a2.corruptedCount, 1);
        expect(a2.hasSavedState, isFalse);

        // 3. Stale generation save fenced cleanly
        a2.setAcceptedGeneration(3);
        expect(a2.queueSave(valid), isFalse);
        expect(a2.staleSaveRejectedCount, 1);

        // 4. Negative wallet coins rejected directly by PlayerWallet
        expect(
          () => PlayerWallet().restore(balance: -10, transactions: const []),
          throwsFormatException,
        );
      },
    );
  });
}
