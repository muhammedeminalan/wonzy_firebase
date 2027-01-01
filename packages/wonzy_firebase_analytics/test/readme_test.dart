// The code of README.md, compiled and run, and the app of the example.

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';

import '../example/main.dart' as example;
import 'support/analytics_stubs.dart';
import 'support/snippets.dart';

const searchOpened = AnalyticsEvent('search_opened');

final class ClubJoined extends AnalyticsEvent {
  ClubJoined({required String kind, required int members})
    : super('club_joined', {'kind': kind, 'members': members});
}

void main() {
  late StubAnalytics sdk;
  late WonzyAnalytics analytics;

  setUp(() {
    sdk = StubAnalytics();
    analytics = WonzyAnalytics(sdk);
  });

  test('every block is in this file', () {
    expectSnippets('README.md', sources: ['test/readme_test.dart']);
  });

  test('the code that needs an app gets as far as asking for it', () {
    void report(AnalyticsError error, StackTrace? stackTrace) {}
    WonzyAnalytics create() {
      final analytics = WonzyAnalytics(
        FirebaseAnalytics.instance,
        onUnexpectedError: (error) => report(error, error.stackTrace),
      );
      return analytics;
    }

    expect(
      create,
      throwsA(isA<FirebaseException>().having((e) => e.code, 'code', 'no-app')),
    );
  });

  test('logs events, a screen and the user', () {
    const userId = 'u1';

    // The README has one line for each call.
    // ignore_for_file: cascade_invocations
    analytics.log(searchOpened);
    analytics.log(ClubJoined(kind: 'chess', members: 12));

    analytics.logScreenView('clubs', screenClass: 'ClubsTab');

    analytics.setUserId(userId);
    analytics.setUserProperty('favorite_kind', value: 'chess');

    expect(sdk.calls.map((call) => call.$1), [
      'search_opened',
      'club_joined',
      'screen_view',
      'setUserId',
      'setUserProperty',
    ]);
    expect(sdk.calls[1].$2, {'kind': 'chess', 'members': 12});
  });

  test('shows the text of an error as it is', () async {
    const event = AnalyticsEvent('club_joined', {'isNew': true});
    final quiet = WonzyAnalytics(sdk, onUnexpectedError: (_) {});

    expectText('README.md', '${(await quiet.log(event)).errorOrNull}');
  });

  test('has every code in its table', () {
    for (final code in AnalyticsErrorCode.values) {
      expectText('README.md', '| `${code.name}` |');
    }
  });

  testWidgets('sends screens without ids', (tester) async {
    final observer = FirebaseAnalyticsObserver(
      analytics: analytics.nativeAnalytics,
      // All clubs are one screen: '/clubs/x7Qz' becomes '/clubs'.
      nameExtractor: (route) => route.name?.split('/').take(2).join('/'),
    );
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF0B57D0),
        navigatorObservers: [observer],
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (_, _, _) => Text('${settings.name}'),
        ),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/clubs/x7Qz').ignore();
    await tester.pumpAndSettle();

    expect(sdk.calls.map((call) => call.$2['name']), ['/', '/clubs']);
  });

  test('saves what the user chose, consent first', () async {
    Future<bool> saveChoice({required bool agreed}) async {
      final consent = await analytics.setConsent(
        analyticsStorage: agreed,
        adStorage: false,
        adUserData: false,
        adPersonalization: false,
      );
      final collection = await analytics.setCollection(enabled: agreed);
      return consent.isSuccess && collection.isSuccess;
    }

    expect(await saveChoice(agreed: true), isTrue);
    expect(sdk.calls.map((call) => call.$1), ['setConsent', 'setCollection']);
  });

  testWidgets('the example logs two events', (tester) async {
    await tester.pumpWidget(example.ClubApp(analytics));
    await tester.tap(find.text('Search'));
    await tester.tap(find.text('Join'));

    expect(sdk.calls.map((call) => call.$1), ['search_opened', 'club_joined']);
  });
}
