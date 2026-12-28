import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

/// User privacy consent states for advertising requests.
enum AdConsentState {
  unknown,
  unavailable,
  pending,
  denied,
  accepted,
}

/// Abstract consent gateway enabling deterministic testing without live UMP.
abstract class AdConsentGateway {
  Future<AdConsentState> requestConsentUpdate();
  Future<bool> canRequestAds();
  Future<bool> isPrivacyOptionsRequired();
  Future<AdConsentState> showPrivacyOptionsForm();
}

/// Production Google UMP consent wrapper with non-blocking error isolation.
class UmpConsentGateway implements AdConsentGateway {
  @override
  Future<AdConsentState> requestConsentUpdate() async {
    try {
      final completer = Completer<AdConsentState>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () async {
          try {
            final required =
                await ConsentInformation.instance.isConsentFormAvailable();
            if (required) {
              ConsentForm.loadAndShowConsentFormIfRequired((formError) async {
                final allowed =
                    await ConsentInformation.instance.canRequestAds();
                if (!completer.isCompleted) {
                  completer.complete(
                    allowed ? AdConsentState.accepted : AdConsentState.denied,
                  );
                }
              });
            } else {
              final allowed = await ConsentInformation.instance.canRequestAds();
              if (!completer.isCompleted) {
                completer.complete(
                  allowed ? AdConsentState.accepted : AdConsentState.denied,
                );
              }
            }
          } catch (_) {
            if (!completer.isCompleted) {
              completer.complete(AdConsentState.unavailable);
            }
          }
        },
        (FormError error) {
          if (!completer.isCompleted) {
            completer.complete(AdConsentState.unavailable);
          }
        },
      );
      return await completer.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => AdConsentState.unavailable,
      );
    } catch (_) {
      return AdConsentState.unavailable;
    }
  }

  @override
  Future<bool> canRequestAds() async {
    try {
      return await ConsentInformation.instance.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> isPrivacyOptionsRequired() async {
    try {
      final status =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      return status == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<AdConsentState> showPrivacyOptionsForm() async {
    try {
      final completer = Completer<AdConsentState>();
      ConsentForm.showPrivacyOptionsForm((formError) async {
        final allowed = await canRequestAds();
        if (!completer.isCompleted) {
          completer.complete(
            allowed ? AdConsentState.accepted : AdConsentState.denied,
          );
        }
      });
      return await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => AdConsentState.unavailable,
      );
    } catch (_) {
      return AdConsentState.unavailable;
    }
  }
}

/// Deterministic mock consent gateway for unit tests.
class MockAdConsentGateway implements AdConsentGateway {
  MockAdConsentGateway({
    this.initialState = AdConsentState.accepted,
    this.allowAds = true,
    this.privacyOptionsRequired = false,
    this.shouldThrow = false,
  });

  AdConsentState initialState;
  bool allowAds;
  bool privacyOptionsRequired;
  bool shouldThrow;
  int requestCount = 0;

  @override
  Future<AdConsentState> requestConsentUpdate() async {
    requestCount++;
    if (shouldThrow) throw StateError('Simulated consent service failure');
    return initialState;
  }

  @override
  Future<bool> canRequestAds() async {
    if (shouldThrow) return false;
    return allowAds &&
        initialState != AdConsentState.denied &&
        initialState != AdConsentState.pending;
  }

  @override
  Future<bool> isPrivacyOptionsRequired() async => privacyOptionsRequired;

  @override
  Future<AdConsentState> showPrivacyOptionsForm() async {
    if (shouldThrow) return AdConsentState.unavailable;
    return initialState;
  }
}
