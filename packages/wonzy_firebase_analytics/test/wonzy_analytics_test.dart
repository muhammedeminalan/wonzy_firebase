import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_analytics/src/analytics_guard.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';

import 'support/analytics_stubs.dart';

const _event = AnalyticsEvent('club_joined');

void main() {
  late StubAnalytics sdk;
  late List<AnalyticsError> reported;
  late WonzyAnalytics analytics;

  setUp(() {
    sdk = StubAnalytics();
    reported = [];
    analytics = WonzyAnalytics(sdk, onUnexpectedError: reported.add);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  /// Fails when the call reaches the SDK or has another outcome.
  Future<void> expectRefused(
    Future<AnalyticsResult<void>> call,
    AnalyticsErrorCode code,
    String message,
  ) async {
    final error = (await call).errorOrNull;
    expect((error?.code, error?.message), (code, message));
    expect(sdk.calls, isEmpty);
  }

  group('a screen view', () {
    test('has a name and a class', () async {
      await analytics.logScreenView('clubs');
      await analytics.logScreenView('x' * 100, screenClass: 'ClubsPage');

      expect(sdk.calls.map((call) => call.$2), [
        {'name': 'clubs', 'class': null},
        {'name': 'x' * 100, 'class': 'ClubsPage'},
      ]);
    });

    test('fails when one of them is empty or too long', () async {
      for (final (name, screenClass, message) in [
        ('', null, '"screen_name" is empty.'),
        ('clubs', '', '"screen_class" is empty.'),
        (
          'x' * 501,
          null,
          '"screen_name" has 501 characters. The limit is 500.',
        ),
      ]) {
        await expectRefused(
          analytics.logScreenView(name, screenClass: screenClass),
          AnalyticsErrorCode.invalidValue,
          'Event "screen_view": $message',
        );
      }
    });
  });

  group('the user id', () {
    test('is set and removed', () async {
      await analytics.setUserId('😀' * 256);
      await analytics.setUserId(null);

      expect(sdk.calls.map((call) => call.$2['id']), ['😀' * 256, null]);
    });

    test('has 1 to 256 characters', () async {
      await expectRefused(
        analytics.setUserId(''),
        AnalyticsErrorCode.invalidValue,
        'The user id is empty. Use null to remove it.',
      );
      await expectRefused(
        analytics.setUserId('x' * 257),
        AnalyticsErrorCode.invalidValue,
        'The user id has 257 characters. The limit is 256.',
      );
    });
  });

  group('a user property', () {
    test('is set and removed', () async {
      await analytics.setUserProperty('x' * 24, value: 'y' * 36);
      await analytics.setUserProperty('kind', value: null);

      expect(sdk.calls, hasLength(2));
      expect(sdk.calls.first.$2, {'x' * 24: 'y' * 36});
      expect(sdk.calls.last.$2, {'kind': null});
    });

    test('has a name of 24 characters and a value of 36 at most', () async {
      await expectRefused(
        analytics.setUserProperty('x' * 25, value: 'a'),
        AnalyticsErrorCode.invalidName,
        'The name of the user property has 25 characters. The limit is 24.',
      );
      // The plugin throws for it, other than for the name of an event.
      await expectRefused(
        analytics.setUserProperty('kulüp', value: 'a'),
        AnalyticsErrorCode.invalidName,
        'The name of the user property must start with a letter from a to z, '
        'and have only such letters, digits and underscores.',
      );
      await expectRefused(
        analytics.setUserProperty('kind', value: 'x' * 37),
        AnalyticsErrorCode.invalidValue,
        'User property "kind" has 37 characters. The limit is 36.',
      );
    });

    test('does not have a name of Firebase', () async {
      for (final name in [
        // https://support.google.com/analytics/answer/13316687, and the last
        // one only in the code of the Android SDK.
        'first_open_after_install',
        'first_open_time',
        'first_visit_time',
        'last_deep_link_referrer',
        'last_gclid',
        'lifetime_user_engagement',
        'non_personalized_ads',
        'session_id',
        'session_number',
        'user_id',
        'google_x',
        'session_user_engagement',
      ]) {
        final result = await analytics.setUserProperty(name, value: 'a');
        expect(
          result.errorOrNull?.code,
          AnalyticsErrorCode.reservedName,
          reason: name,
        );
      }
      expect(sdk.calls, isEmpty);
    });
  });

  test('passes each kind of consent on', () async {
    await analytics.setConsent(analyticsStorage: true);
    await analytics.setConsent(
      adStorage: false,
      adUserData: true,
      adPersonalization: false,
    );

    expect(sdk.calls.map((call) => call.$2), [
      {
        'analyticsStorage': true,
        'adStorage': null,
        'adUserData': null,
        'adPersonalization': null,
      },
      {
        'analyticsStorage': null,
        'adStorage': false,
        'adUserData': true,
        'adPersonalization': false,
      },
    ]);
  });

  test('switches collection off and on', () async {
    await analytics.setCollection(enabled: false);
    final result = await analytics.setCollection(enabled: true);

    expect(result.isSuccess, isTrue);
    expect(sdk.calls.map((call) => call.$2['enabled']), [false, true]);
  });

  test('an error has a text without a message too', () {
    const error = AnalyticsError(AnalyticsErrorCode.unsupportedPlatform);
    expect('$error', 'AnalyticsError(unsupportedPlatform)');
  });

  group('an error', () {
    test('of the SDK is returned and reported by every call', () async {
      final error = sdk.error = PlatformException(
        code: 'firebase_analytics',
        message: 'broken',
      );

      for (final call in [
        () => analytics.log(_event),
        () => analytics.logScreenView('clubs'),
        () => analytics.setUserId('u1'),
        () => analytics.setUserProperty('kind', value: 'a'),
        () => analytics.setConsent(adStorage: true),
        () => analytics.setCollection(enabled: false),
      ]) {
        reported.clear();
        final failure = (await call()).errorOrNull!;

        expect(failure.code, AnalyticsErrorCode.unknown);
        expect(failure.message, 'broken');
        expect(failure.cause, same(error));
        expect('${failure.stackTrace}', contains('the SDK'));
        expect('$failure', 'AnalyticsError(unknown, message: broken)');
        expect(reported, [same(failure)]);
      }
    });

    test('of Firebase keeps its text', () async {
      final error = sdk.error = FirebaseException(
        plugin: 'firebase_analytics',
        message: 'broken',
      );

      final failure = (await analytics.log(_event)).errorOrNull!;

      expect(
        (failure.code, failure.message, failure.cause),
        (AnalyticsErrorCode.unknown, 'broken', error),
      );
    });

    test('from somewhere else is left out', () async {
      sdk.error = const FormatException('bad', 'secret');

      final failure = (await analytics.log(_event)).errorOrNull!;

      expect(failure.code, AnalyticsErrorCode.unknown);
      expect(failure.message, contains('FormatException'));
      expect(failure.cause, isNull);
      expect('${failure.stackTrace}', contains('the SDK'));
      expect('$failure', isNot(contains('secret')));
    });

    test('of a wrong event leads to the line that logged it', () async {
      await analytics.log(const AnalyticsEvent('error'));

      expect(
        '${reported.single.stackTrace}',
        contains('wonzy_analytics_test.dart'),
      );
    });

    test('on a platform without Analytics is expected', () async {
      // What a plugin without an implementation throws, in two kinds.
      for (final error in <Object>[
        PlatformException(code: 'channel-error', message: 'No channel.'),
        MissingPluginException(),
        FirebaseException(plugin: 'firebase_analytics'),
      ]) {
        sdk.error = error;
        for (final platform in TargetPlatform.values) {
          debugDefaultTargetPlatformOverride = platform;
          final hasAnalytics = switch (platform) {
            TargetPlatform.android ||
            TargetPlatform.iOS ||
            TargetPlatform.macOS => true,
            _ => false,
          };
          reported.clear();
          final failure = (await analytics.log(_event)).errorOrNull!;
          expect(failure.code == AnalyticsErrorCode.unknown, hasAnalytics);
          expect(reported, hasLength(hasAnalytics ? 1 : 0));
          if (hasAnalytics) continue;
          expect(failure.code, AnalyticsErrorCode.unsupportedPlatform);
          expect(failure.message, 'There is no Analytics on ${platform.name}.');
          expect(failure.cause, same(error));
        }
      }
    });

    test('in a browser on Windows is not about the platform', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final result = await const AnalyticsGuard(
        null,
        isDebug: false,
        isWeb: true,
      ).run(() => throw PlatformException(code: 'x'));

      expect(result.errorOrNull?.code, AnalyticsErrorCode.unknown);
    });

    test('from somewhere else is left out on Windows too', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      sdk.error = const FormatException('bad', 'secret');

      final failure = (await analytics.log(_event)).errorOrNull!;

      expect(failure.code, AnalyticsErrorCode.unknown);
      expect(failure.cause, isNull);
      expect(reported, [same(failure)]);
    });

    test('does not get out of the listener', () async {
      for (final listener in <void Function(AnalyticsError)>[
        (_) => throw StateError('broken'),
        (_) async => throw StateError('broken later'),
      ]) {
        final analytics = WonzyAnalytics(sdk, onUnexpectedError: listener);
        final result = await analytics.log(const AnalyticsEvent(''));
        expect(result.isSuccess, isFalse);
        await pumpEventQueue();
      }
    });

    test('is printed when nobody listens, in a debug build', () async {
      final printed = <String?>[];
      final before = debugPrint;
      debugPrint = (message, {wrapWidth}) => printed.add(message);
      addTearDown(() => debugPrint = before);
      Future<void> fail() => throw PlatformException(code: 'x', message: 'bad');

      await analytics.log(const AnalyticsEvent('error'));
      await const AnalyticsGuard(null, isDebug: false).run(fail);
      const AnalyticsGuard(null, isDebug: false).warn('careful');
      expect(printed, isEmpty);

      await WonzyAnalytics(sdk).log(const AnalyticsEvent('error'));
      expect(
        printed.single,
        'wonzy_firebase_analytics: AnalyticsError(reservedName, message: The '
        'event name is "error". Firebase keeps that for itself.)',
      );
    });
  });

  test('can be called without await', () async {
    // The analyzer would complain about these lines without awaitNotRequired.
    analytics
      ..log(_event)
      ..logScreenView('clubs')
      ..setUserId('u1')
      ..setUserProperty('kind', value: 'a');

    await pumpEventQueue();
    expect(sdk.calls, hasLength(4));
  });
}
