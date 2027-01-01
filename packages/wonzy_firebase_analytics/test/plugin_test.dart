// What the real plugin sends to the platform. The other tests use a stub, which
// would not notice when the plugin refuses what the checks let pass.

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';

class _App extends Fake implements FirebaseApp {
  @override
  String get name => '[DEFAULT]';
}

void main() {
  const codec = StandardMessageCodec();
  const channel =
      'dev.flutter.pigeon.firebase_analytics_platform_interface.'
      'FirebaseAnalyticsHostApi';
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late WonzyAnalytics analytics;

  setUp(() {
    analytics = WonzyAnalytics(
      FirebaseAnalytics.instanceFor(app: _App()),
      onUnexpectedError: (_) {},
    );
  });

  /// Answers [method] and writes down its arguments.
  List<Object?> listenTo(String method, {List<Object?> answer = const [null]}) {
    final heard = <Object?>[];
    messenger.setMockMessageHandler('$channel.$method', (message) async {
      heard.add(codec.decodeMessage(message));
      return codec.encodeMessage(answer);
    });
    addTearDown(
      () => messenger.setMockMessageHandler('$channel.$method', null),
    );
    return heard;
  }

  test('an event at the limits arrives', () async {
    final heard = listenTo('logEvent');
    final parameters = {
      for (var i = 0; i < 25; i++) 'ü$i'.padRight(40, '_'): 'x' * 100,
    };

    final result = await analytics.log(AnalyticsEvent('ü' * 40, parameters));

    expect(result.isSuccess, isTrue, reason: '${result.errorOrNull}');
    expect(heard.single, [
      {'eventName': 'ü' * 40, 'parameters': parameters},
    ]);
  });

  test('a screen view arrives', () async {
    final heard = listenTo('logEvent');

    await analytics.logScreenView('clubs', screenClass: 'ClubsPage');

    expect(heard.single, [
      {
        'eventName': 'screen_view',
        'parameters': {'screen_name': 'clubs', 'screen_class': 'ClubsPage'},
      },
    ]);
  });

  test('a user property at the limits arrives', () async {
    final heard = listenTo('setUserProperty');

    await analytics.setUserProperty('a' * 24, value: 'x' * 36);

    expect(heard.single, ['a' * 24, 'x' * 36]);
  });

  test('an error of the platform is a failure', () async {
    listenTo('logEvent', answer: ['firebase_analytics', 'broken', null]);

    final result = await analytics.log(const AnalyticsEvent('joined'));

    expect(result.errorOrNull?.code, AnalyticsErrorCode.unknown);
    expect(result.errorOrNull?.message, 'broken');
  });

  test('a plugin that is not there is a failure', () async {
    final result = await analytics.log(const AnalyticsEvent('joined'));

    expect(result.errorOrNull?.code, AnalyticsErrorCode.unknown);
    expect(result.errorOrNull?.cause, isA<PlatformException>());
  });
}
