/// Target advertising environment.
enum AdEnvironment {
  test,
  production,
}

/// Typed AdMob configuration separating Google test IDs from production IDs.
class AdConfig {
  const AdConfig({
    required this.environment,
    required this.androidAppId,
    required this.rewardedAdUnitId,
    required this.interstitialAdUnitId,
    this.interstitialEveryNCompletedMissions = 3,
    this.interstitialCooldown = const Duration(minutes: 3),
    this.adsEnabled = true,
  });

  /// Official Google Mobile Ads Android test IDs for development & QA.
  factory AdConfig.test({bool adsEnabled = true}) {
    return AdConfig(
      environment: AdEnvironment.test,
      androidAppId: testAndroidAppId,
      rewardedAdUnitId: testAndroidRewardedAdUnitId,
      interstitialAdUnitId: testAndroidInterstitialAdUnitId,
      adsEnabled: adsEnabled,
    );
  }

  /// Resolves configuration from `--dart-define` flags without source rewrites.
  ///
  /// Defaults to [AdConfig.test] unless `ADMOB_PRODUCTION=true` is supplied.
  /// When `ADMOB_PRODUCTION=true`, never falls back silently to Google test IDs;
  /// missing/test IDs leave [hasValidProductionIds] false so [MonetizationService]
  /// fails safely with a clear diagnostic.
  factory AdConfig.fromEnvironment() {
    const isProd = bool.fromEnvironment('ADMOB_PRODUCTION', defaultValue: false);
    if (!isProd) {
      return AdConfig.test();
    }
    const appId = String.fromEnvironment('ADMOB_ANDROID_APP_ID');
    const rewardedId = String.fromEnvironment('ADMOB_REWARDED_UNIT_ID');
    const interstitialId = String.fromEnvironment('ADMOB_INTERSTITIAL_UNIT_ID');
    return const AdConfig(
      environment: AdEnvironment.production,
      androidAppId: appId,
      rewardedAdUnitId: rewardedId,
      interstitialAdUnitId: interstitialId,
    );
  }

  static const String testAndroidAppId =
      'ca-app-pub-3940256099942544~3347511713';
  static const String testAndroidRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String testAndroidInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  final AdEnvironment environment;
  final String androidAppId;
  final String rewardedAdUnitId;
  final String interstitialAdUnitId;
  final int interstitialEveryNCompletedMissions;
  final Duration interstitialCooldown;
  final bool adsEnabled;

  bool get isTestMode => environment == AdEnvironment.test;

  bool get hasValidProductionIds =>
      environment == AdEnvironment.production &&
      androidAppId.isNotEmpty &&
      rewardedAdUnitId.isNotEmpty &&
      interstitialAdUnitId.isNotEmpty &&
      androidAppId != testAndroidAppId &&
      rewardedAdUnitId != testAndroidRewardedAdUnitId &&
      interstitialAdUnitId != testAndroidInterstitialAdUnitId;
}
