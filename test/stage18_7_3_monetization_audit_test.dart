import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/monetization/ad_config.dart';
import 'package:construction_simulator/core/monetization/ad_provider.dart';
import 'package:construction_simulator/core/monetization/consent_service.dart';
import 'package:construction_simulator/core/monetization/monetization_service.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/features/settings/settings_screen.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.7.3 — Complete Monetization Audit', () {
    test('AdConfig test vs production separation and safe failure on missing prod IDs', () async {
      final testCfg = AdConfig.test();
      expect(testCfg.isTestMode, isTrue);
      expect(testCfg.androidAppId, AdConfig.testAndroidAppId);
      expect(testCfg.rewardedAdUnitId, AdConfig.testAndroidRewardedAdUnitId);
      expect(testCfg.interstitialAdUnitId, AdConfig.testAndroidInterstitialAdUnitId);

      const missingProdCfg = AdConfig(
        environment: AdEnvironment.production,
        androidAppId: '',
        rewardedAdUnitId: '',
        interstitialAdUnitId: '',
      );
      expect(missingProdCfg.hasValidProductionIds, isFalse);

      final prodFailService = MonetizationService(
        config: missingProdCfg,
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(),
      );
      await prodFailService.initialize();
      expect(prodFailService.snapshot.sdkInitialized, isFalse);
      expect(await prodFailService.canRequestAdsNow(), isFalse);
      prodFailService.dispose();
    });

    testWidgets('Disposal while rewarded/interstitial callbacks are pending does not throw', (tester) async {
      final rewardedCompleter = Completer<RewardedAdResult>();
      final sdk = MockAdSdkGateway(
        onShowRewarded: (_, _) => rewardedCompleter.future,
      );
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk,
      );
      await service.initialize();

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: service,
      );
      await game.world.onLoad();
      final m1 = game.campaignManager.config.missions.first;
      game.campaignManager.selectMission(m1.missionId);
      game.missionManager.startMission();
      game.missionManager.restoreAttemptSnapshot(
        m1,
        MissionSnapshot(
          missionId: m1.missionId,
          worldGeneration: game.campaignManager.worldGeneration,
          state: MissionState.completed,
          missionStarted: true,
          maxDepthAchievedPx: m1.requiredDepthPx,
          excavatedVolume: m1.requiredVolume,
          disposedVolume: m1.requiredVolume,
          creditedBucketSoilVolume: 0.0,
          rewardClaimed: true,
          coinsAwarded: m1.rewardCoins,
        ),
        activeGeneration: game.campaignManager.worldGeneration,
      );
      game.missionManager.reopenCompletionModal();
      game.campaignManager.onMissionCompleted(m1, game.missionManager.progress);
      game.missionManager.notifyUiChanged();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MissionCompletedOverlayWidget(game: game),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('mission_btn_watch_bonus_ad')));
      await tester.pump(const Duration(milliseconds: 10));

      // Dispose widget and service while rewarded ad is still pending
      await tester.pumpWidget(const SizedBox.shrink());
      service.dispose();
      rewardedCompleter.complete(
        const RewardedAdResult(shown: true, rewardEarned: true),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      game.disposeSession();
    });

    testWidgets('Settings privacy-options access works and renders cleanly across all 6 resolutions', (tester) async {
      final outDir = Directory('verification/stage18_7_3');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final consent = MockAdConsentGateway(
        initialState: AdConsentState.denied,
        allowAds: false,
        privacyOptionsRequired: true,
      );
      final sdk = MockAdSdkGateway();
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: consent,
        sdkGateway: sdk,
      );
      await service.initialize();
      expect(service.snapshot.privacyOptionsRequired, isTrue);
      expect(service.snapshot.sdkInitialized, isFalse);

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: service,
      );
      final settingsController = SettingsController();

      // Update consent via privacy button
      consent.initialState = AdConsentState.accepted;
      consent.allowAds = true;

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            game: game,
            settingsController: settingsController,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final privacyBtn = find.byKey(const ValueKey('settings_btn_privacy_options'));
      expect(privacyBtn, findsOneWidget);
      await tester.tap(privacyBtn);
      await tester.pumpAndSettle();

      expect(service.snapshot.consentState, AdConsentState.accepted);
      expect(service.snapshot.sdkInitialized, isTrue);

      final configs = <({String name, Size size, double textScale})>[
        (name: 'settings_privacy_797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: 'settings_privacy_800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: 'settings_privacy_1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: 'settings_privacy_1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: 'settings_privacy_2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: 'settings_privacy_2560x1600', size: const Size(2560, 1600), textScale: 1.0),
      ];

      for (final c in configs) {
        tester.view.physicalSize = c.size;
        tester.view.devicePixelRatio = 1.0;
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: c.size,
                textScaler: TextScaler.linear(c.textScale),
              ),
              child: RepaintBoundary(
                key: boundaryKey,
                child: SettingsScreen(
                  game: game,
                  settingsController: settingsController,
                  onBack: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/${c.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      settingsController.dispose();
      game.disposeSession();
      service.dispose();
    });
  });
}
