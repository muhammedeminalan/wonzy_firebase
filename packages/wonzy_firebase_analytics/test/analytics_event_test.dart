import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';

import 'support/analytics_stubs.dart';

void main() {
  late StubAnalytics sdk;
  late WonzyAnalytics analytics;
  late List<String> warnings;

  setUp(() {
    sdk = StubAnalytics();
    warnings = [];
    final printBefore = debugPrint;
    debugPrint = (message, {wrapWidth}) => warnings.add(message!);
    addTearDown(() => debugPrint = printBefore);
    // The listener keeps the errors out of the output.
    analytics = WonzyAnalytics(sdk, onUnexpectedError: (_) {});
  });

  /// The error of an event that must not reach the SDK.
  Future<(AnalyticsErrorCode, String)> refused(
    String name, [
    Map<String, Object?> parameters = const {},
  ]) async {
    final result = await analytics.log(AnalyticsEvent(name, parameters));
    final error = result.errorOrNull!;
    expect(sdk.calls, isEmpty);
    expect(error.cause, isNull);
    expect(error.isUnexpected, isTrue);
    return (error.code, error.message!);
  }

  /// Fails when the event does not arrive, or has other warnings than
  /// [warning].
  Future<void> expectSent(
    String name, [
    Map<String, Object?> parameters = const {},
    String? warning,
  ]) async {
    sdk.calls.clear();
    warnings.clear();
    final result = await analytics.log(AnalyticsEvent(name, parameters));
    expect(result.isSuccess, isTrue, reason: '${result.errorOrNull}');
    expect(sdk.calls.single.$1, name);
    expect(sdk.calls.single.$2, parameters);
    expect(warnings, [
      if (warning != null) 'wonzy_firebase_analytics: $warning',
    ]);
  }

  test('sends the name and the parameters that have a value', () async {
    final result = await analytics.log(
      const AnalyticsEvent('club_joined', {
        'kind': 'chess',
        'members': 12,
        'rating': 4.5,
        'city': null,
      }),
    );

    expect(result, const FireSuccess<void, AnalyticsError>(null));
    final (name, parameters) = sdk.calls.single;
    expect(name, 'club_joined');
    expect(parameters, {'kind': 'chess', 'members': 12, 'rating': 4.5});
  });

  test('has no parameters in its text, which can be data of a user', () {
    const event = AnalyticsEvent('search', {'term': 'secret'});
    expect('$event', 'AnalyticsEvent(search)');
  });

  group('a name', () {
    test('has 1 to 40 characters', () async {
      expect((await refused('')).$1, AnalyticsErrorCode.invalidName);
      expect(await refused('a' * 41), (
        AnalyticsErrorCode.invalidName,
        'The event name has 41 characters. The limit is 40.',
      ));
      await expectSent('a');
      await expectSent('a' * 40);
      // A letter that takes two places in a Dart string.
      await expectSent('𐐀' * 40);
    });

    test('starts with a letter, then letters, digits and _', () async {
      for (final name in [
        '1st_visit',
        '_private',
        'two words',
        'with-dash',
        'a@example.com',
        'smile😀',
        '\u0308a',
        'line\n',
      ]) {
        final (code, message) = await refused(name);
        expect(code, AnalyticsErrorCode.invalidName, reason: name);
        expect(message, isNot(contains(name)));
      }
      // With an accent as a letter of its own, too.
      for (final name in [
        'Step_2_done',
        'kulüp_katıldı',
        'клуб_открыт',
        '俱乐部',
        'kulu\u0308p',
      ]) {
        await expectSent(name);
      }
    });

    test('does not start with a prefix of Firebase', () async {
      for (final prefix in ['firebase_', 'google_', 'ga_']) {
        expect(await refused('${prefix}x'), (
          AnalyticsErrorCode.reservedName,
          'The event name starts with "$prefix". Firebase keeps that for '
              'itself.',
        ));
      }
      await expectSent('firebase');
      await expectSent('gallery_opened');
    });

    test('is not one that Firebase logs itself', () async {
      // The list of the plugin, which throws for each of them. Then the two
      // that only https://support.google.com/analytics/answer/13316687 has.
      const names =
          'ad_activeview ad_click ad_exposure ad_query ad_reward '
          'adunit_exposure app_background app_clear_data app_exception '
          'app_remove app_store_refund app_store_subscription_cancel '
          'app_store_subscription_convert app_store_subscription_renew '
          'app_uninstall app_update app_upgrade dynamic_link_app_open '
          'dynamic_link_app_update dynamic_link_first_open error first_open '
          'first_visit in_app_purchase notification_dismiss '
          'notification_foreground notification_open notification_receive '
          'os_update session_start session_start_with_rollout user_engagement '
          'app_install notification_send';
      for (final name in names.split(' ')) {
        final (code, message) = await refused(name);
        expect(code, AnalyticsErrorCode.reservedName, reason: name);
        expect(message, contains('"$name"'));
      }
      await expectSent('purchase');
      await expectSent('Error');
    });
  });

  group('the parameters', () {
    test('are 100 at most, with a warning for more than 25', () async {
      Map<String, Object?> numbers(int count) => {
        for (var i = 0; i < count; i++) 'p$i': i,
      };

      await expectSent('many', numbers(25));
      for (final count in [26, 100]) {
        await expectSent(
          'many',
          numbers(count),
          'Event "many" has $count parameters. Without Analytics 360 the limit '
              'is 25, and Analytics leaves the others out.',
        );
      }
      sdk.calls.clear();
      expect(await refused('many', numbers(101)), (
        AnalyticsErrorCode.tooManyParameters,
        'Event "many" has 101 parameters. The limit is 100.',
      ));
    });

    test('have names with the same rules, which are not told', () async {
      expect(await refused('joined', {'kind': 1, 'a@example.com': 2}), (
        AnalyticsErrorCode.invalidName,
        'Event "joined": the name of parameter 2 must start with a letter, and '
            'have only letters, digits and underscores.',
      ));
      expect(
        (await refused('joined', {'x' * 41: null})).$1,
        AnalyticsErrorCode.invalidName,
      );
      expect(
        (await refused('joined', {'ga_id': 1})).$1,
        AnalyticsErrorCode.reservedName,
      );
      await expectSent('joined', {'x' * 40: 1, 'error': 1});
    });

    test('have texts that are never told, with a limit', () async {
      await expectSent('joined', {'empty': ''});
      for (final (name, standard, limit) in [
        ('kind', 100, 500),
        ('page_title', 300, 500),
        ('page_referrer', 420, 500),
        ('page_location', 1000, 1000),
      ]) {
        // Both SDKs count an emoji once. In a Dart string it has the length 2.
        await expectSent('joined', {name: '😀' * standard});
        if (standard < limit) {
          await expectSent(
            'joined',
            {name: '😀' * limit},
            'Event "joined": "$name" has $limit characters. Without Analytics '
                '360 the limit is $standard, and Analytics leaves the '
                'parameter out.',
          );
        }
        sdk.calls.clear();
        expect(await refused('joined', {name: '😀' * (limit + 1)}), (
          AnalyticsErrorCode.invalidValue,
          'Event "joined": "$name" has ${limit + 1} characters. The limit is '
              '$limit.',
        ));
      }
    });

    test('of a purchase are a value and its currency', () async {
      const warning =
          'Event "purchase" has a "value" without a "currency" of three '
          'letters, such as "EUR". Analytics leaves the value out.';
      await expectSent('purchase', {'value': 9.9, 'currency': 'EUR'});
      await expectSent('purchase', {'coupon': 'A'});
      await expectSent('level_done', {'value': 3});
      await expectSent('purchase', {'value': 9.9}, warning);
      await expectSent('purchase', {'value': 9, 'currency': '€'}, warning);
      await expectSent('purchase', {'value': 9, 'currency': 'EURO'}, warning);
    });

    test('of a screen view are not empty', () async {
      for (final name in ['screen_name', 'screen_class']) {
        expect(await refused('screen_view', {name: ''}), (
          AnalyticsErrorCode.invalidValue,
          'Event "screen_view": "$name" is empty.',
        ));
        await expectSent('joined', {name: ''});
        sdk.calls.clear();
      }
      await expectSent('screen_view', {'screen_name': 'clubs', 'tab': ''});
    });

    test('are texts or numbers', () async {
      expect(await refused('joined', {'isNew': true}), (
        AnalyticsErrorCode.invalidValue,
        'Event "joined": "isNew" is a bool. Only a String or a num can be '
            'sent.',
      ));
      final (code, message) = await refused('joined', {
        'names': ['secret'],
      });
      expect(code, AnalyticsErrorCode.invalidValue);
      expect(message, isNot(contains('secret')));
    });
  });
}
