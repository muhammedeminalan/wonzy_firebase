import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_test/flutter_test.dart';

/// The SDK. Writes down every call, and throws [error] while it is set.
final class StubAnalytics extends Fake implements FirebaseAnalytics {
  /// One record for every call, in order.
  final calls = <(String, Map<String, Object?>)>[];

  /// What every call throws.
  Object? error;

  Future<void> _call(String name, Map<String, Object?> arguments) async {
    calls.add((name, arguments));
    if (error case final error?) {
      Error.throwWithStackTrace(error, StackTrace.fromString('the SDK'));
    }
  }

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
    List<AnalyticsEventItem>? items,
    AnalyticsCallOptions? callOptions,
  }) => _call(name, {...?parameters});

  @override
  Future<void> logScreenView({
    String? screenClass,
    String? screenName,
    Map<String, Object>? parameters,
    AnalyticsCallOptions? callOptions,
  }) => _call('screen_view', {'name': screenName, 'class': screenClass});

  @override
  Future<void> setUserId({String? id, AnalyticsCallOptions? callOptions}) =>
      _call('setUserId', {'id': id});

  @override
  Future<void> setUserProperty({
    required String name,
    required String? value,
    AnalyticsCallOptions? callOptions,
  }) => _call('setUserProperty', {name: value});

  @override
  Future<void> setConsent({
    bool? adStorageConsentGranted,
    bool? analyticsStorageConsentGranted,
    bool? adPersonalizationSignalsConsentGranted,
    bool? adUserDataConsentGranted,
    bool? functionalityStorageConsentGranted,
    bool? personalizationStorageConsentGranted,
    bool? securityStorageConsentGranted,
  }) => _call('setConsent', {
    'analyticsStorage': analyticsStorageConsentGranted,
    'adStorage': adStorageConsentGranted,
    'adUserData': adUserDataConsentGranted,
    'adPersonalization': adPersonalizationSignalsConsentGranted,
  });

  @override
  Future<void> setAnalyticsCollectionEnabled(bool enabled) =>
      _call('setCollection', {'enabled': enabled});
}
