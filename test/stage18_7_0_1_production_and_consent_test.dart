import 'dart:io';

import 'package:construction_simulator/core/monetization/ad_config.dart';
import 'package:construction_simulator/core/monetization/ad_provider.dart';
import 'package:construction_simulator/core/monetization/consent_service.dart';
import 'package:construction_simulator/core/monetization/monetization_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.7.0.1 — Production AdMob Config & Consent-Gating Verification', () {
    test('AndroidManifest and build.gradle.kts wire admobAppId placeholder cleanly', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();

      expect(
        manifest.contains('com.google.android.gms.ads.APPLICATION_ID'),
        isTrue,
      );
      expect(manifest.contains(r'${admobAppId}'), isTrue);
      expect(gradle.contains('manifestPlaceholders["admobAppId"]'), isTrue);
      expect(gradle.contains(AdConfig.testAndroidAppId), isTrue);
      expect(gradle.contains('ADMOB_ANDROID_APP_ID'), isTrue);
    });

    test('Missing or test App ID in production config fails safely without SDK init', () async {
      const missingProdCfg = AdConfig(
        environment: AdEnvironment.production,
        androidAppId: '',
        rewardedAdUnitId: 'ca-app-pub-1111111111111111/3333333333',
        interstitialAdUnitId: 'ca-app-pub-1111111111111111/4444444444',
      );
      expect(missingProdCfg.hasValidProductionIds, isFalse);

      final consent = MockAdConsentGateway(initialState: AdConsentState.accepted);
      final sdk = MockAdSdkGateway();
      final service = MonetizationService(
        config: missingProdCfg,
        consentGateway: consent,
        sdkGateway: sdk,
      );

      await service.initialize();
      expect(sdk.initializeCalls, 0);
      expect(consent.requestCount, 0);
      expect(service.snapshot.sdkInitialized, isFalse);
      expect(service.snapshot.rewardedState, AdLoadState.unavailable);
      expect(service.snapshot.lastError, contains('Missing or test AdMob IDs'));
      expect(await service.canRequestAdsNow(), isFalse);
      service.dispose();
    });

    test('Consent unknown, pending, denied, and unavailable with canRequestAds==false block all requests', () async {
      for (final state in [
        AdConsentState.unknown,
        AdConsentState.pending,
        AdConsentState.denied,
        AdConsentState.unavailable,
      ]) {
        final consent = MockAdConsentGateway(
          initialState: state,
          allowAds: false,
        );
        final sdk = MockAdSdkGateway();
        final service = MonetizationService(
          config: AdConfig.test(),
          consentGateway: consent,
          sdkGateway: sdk,
        );

        await service.initialize();
        expect(sdk.initializeCalls, 0);
        expect(service.snapshot.sdkInitialized, isFalse);
        expect(await service.canRequestAdsNow(), isFalse);
        service.dispose();
      }
    });

    test('canRequestAds == true with accepted consent allows SDK init and canRequestAdsNow', () async {
      final consent = MockAdConsentGateway(
        initialState: AdConsentState.accepted,
        allowAds: true,
        privacyOptionsRequired: true,
      );
      final sdk = MockAdSdkGateway(initSuccess: true);
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: consent,
        sdkGateway: sdk,
      );

      await service.initialize();
      expect(sdk.initializeCalls, 1);
      expect(service.snapshot.sdkInitialized, isTrue);
      expect(await service.canRequestAdsNow(), isTrue);

      // Duplicate initialization does not re-initialize SDK
      await service.initialize();
      expect(sdk.initializeCalls, 1);

      // If consent later flips to disallowed, canRequestAdsNow() returns false
      consent.allowAds = false;
      expect(await service.canRequestAdsNow(), isFalse);

      service.dispose();
      expect(await service.canRequestAdsNow(), isFalse);
    });

    test('Consent timeout/failure does not mark consent granted permanently', () async {
      final consent = MockAdConsentGateway(shouldThrow: true, allowAds: false);
      final sdk = MockAdSdkGateway();
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: consent,
        sdkGateway: sdk,
      );

      await service.initialize();
      expect(service.snapshot.consentState, AdConsentState.unavailable);
      expect(service.snapshot.sdkInitialized, isFalse);
      expect(await service.canRequestAdsNow(), isFalse);
      service.dispose();
    });
  });
}
