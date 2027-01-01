import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

import 'support/messaging_stubs.dart';

void main() {
  late StubMessaging sdk;
  late WonzyMessaging messaging;
  late List<MessagingError> reported;

  setUp(() {
    sdk = StubMessaging();
    reported = [];
    messaging = WonzyMessaging(
      sdk,
      config: MessagingConfig(onUnexpectedError: reported.add),
    );
  });

  test('subscribes and unsubscribes', () async {
    expect((await messaging.subscribeToTopic('news')).isSuccess, isTrue);
    expect((await messaging.unsubscribeFromTopic('news')).isSuccess, isTrue);
    expect(sdk.calls, ['subscribe news', 'unsubscribe news']);
  });

  test('accepts every name that Firebase accepts', () async {
    for (final name in ['a', 'A-1_b.c~d%20', 'x' * 900]) {
      final result = await messaging.subscribeToTopic(name);
      expect(result.isSuccess, isTrue, reason: name);
    }
  });

  test('refuses every other name before the call, and reports it', () async {
    final names = ['', 'a b', '/topics/news', 'haber/spor', 'çay', 'a\n'];
    for (final name in [...names, 'x' * 901]) {
      for (final result in [
        await messaging.subscribeToTopic(name),
        await messaging.unsubscribeFromTopic(name),
      ]) {
        expect(
          result.errorOrNull?.code,
          MessagingErrorCode.invalidTopic,
          reason: name,
        );
      }
    }
    expect(sdk.calls, isEmpty);
    expect(reported, hasLength(14));
  });

  for (final (place, goThere) in [
    ('the web', runOnWeb),
    ('Windows', () => runOn(TargetPlatform.windows)),
  ]) {
    test('do not exist on $place', () async {
      goThere();

      for (final result in [
        await messaging.subscribeToTopic('news'),
        await messaging.unsubscribeFromTopic('news'),
      ]) {
        expect(
          result.errorOrNull?.code,
          MessagingErrorCode.unsupportedPlatform,
        );
      }
      expect(sdk.calls, isEmpty);
    });
  }

  test('need an address of Apple', () async {
    sdk.error = FirebaseException(
      plugin: 'firebase_messaging',
      code: 'apns-token-not-set',
    );

    final result = await messaging.subscribeToTopic('news');

    expect(result.errorOrNull?.code, MessagingErrorCode.apnsTokenMissing);
  });
}
