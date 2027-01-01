import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

import 'support/messaging_stubs.dart';

FirebaseException _sdk(String code) =>
    FirebaseException(plugin: 'firebase_messaging', code: code);

void main() {
  late StubMessaging sdk;
  late WonzyMessaging messaging;

  setUp(() {
    sdk = StubMessaging();
    messaging = WonzyMessaging(sdk);
  });

  group('getToken', () {
    test('returns the token', () async {
      expect((await messaging.getToken()).dataOrNull, 'token-1');
    });

    test('says at once that Apple has given no address yet', () async {
      runOn(TargetPlatform.iOS);
      sdk.error = _sdk('apns-token-not-set');

      final result = await messaging.getToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.apnsTokenMissing);
      expect(result.errorOrNull?.isUnexpected, isFalse);
    });

    test('does not wait for ever', () {
      fakeAsync((async) {
        sdk.delay = Completer<void>().future;
        MessagingResult<String>? result;
        unawaited(messaging.getToken().then((value) => result = value));

        async.elapse(const Duration(seconds: 15));

        expect(result?.errorOrNull?.code, MessagingErrorCode.timeout);
      });
    });

    test('no token is a failure, not an empty text', () async {
      for (final nothing in [null, '']) {
        sdk.token = nothing;
        final result = await messaging.getToken();
        expect(result.errorOrNull?.code, MessagingErrorCode.unknown);
      }
    });

    test('is unsupported on Windows', () async {
      runOn(TargetPlatform.windows);

      final result = await messaging.getToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.unsupportedPlatform);
    });
  });

  group('getToken on the web', () {
    setUp(() {
      runOnWeb();
      messaging = WonzyMessaging(
        sdk,
        config: const MessagingConfig(webVapidKey: 'key'),
      );
    });

    test('sends the key of the project', () async {
      expect((await messaging.getToken()).dataOrNull, 'token-1');
      expect(sdk.calls.last, 'getToken key');
    });

    test('is misconfigured without a key, and reports it', () async {
      for (final key in [null, '']) {
        final reported = <MessagingError>[];
        final messaging = WonzyMessaging(
          sdk,
          config: MessagingConfig(
            webVapidKey: key,
            onUnexpectedError: reported.add,
          ),
        );

        final result = await messaging.getToken();

        expect(result.errorOrNull?.code, MessagingErrorCode.misconfigured);
        expect(reported, [result.errorOrNull]);
      }
      expect(sdk.calls, isEmpty);
    });

    test('does not ask the user', () async {
      // The SDK would do that.
      sdk.status = AuthorizationStatus.notDetermined;

      final result = await messaging.getToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.permissionDenied);
      expect(sdk.calls, ['getNotificationSettings']);
    });

    test('fails when the permission cannot be read', () async {
      sdk.settingsError = StateError('odd');

      final result = await messaging.getToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.unknown);
      expect(sdk.calls, ['getNotificationSettings']);
    });

    test('is unsupported when the SDK does nothing in this browser', () async {
      sdk
        ..isBrowserSupported = false
        ..token = null;

      final result = await messaging.getToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.unsupportedPlatform);
    });
  });

  group('watchToken', () {
    late List<String> heard;

    StreamSubscription<MessagingResult<String>> listen() =>
        messaging.watchToken().listen(
          (event) => heard.add(
            event.fold(
              onSuccess: (token) => token,
              onFailure: (error) => error.code.name,
            ),
          ),
        );

    setUp(() => heard = []);

    test('starts with the token of now, and has every new one', () async {
      listen();
      await pumpEventQueue();
      sdk.tokens.add('token-2');
      await pumpEventQueue();

      expect(heard, ['token-1', 'token-2']);
    });

    test('has the token as soon as Apple has given an address', () async {
      runOn(TargetPlatform.iOS);
      sdk.error = _sdk('apns-token-not-set');
      listen();
      await pumpEventQueue();
      expect(heard, ['apnsTokenMissing']);

      sdk.tokens.add('token-1');
      await pumpEventQueue();
      expect(heard, ['apnsTokenMissing', 'token-1']);
    });

    test('does not repeat a token that comes as an event as well', () async {
      final answer = Completer<void>();
      sdk.delay = answer.future;
      listen();
      sdk.tokens.add('token-1');
      answer.complete();
      await pumpEventQueue();

      expect(heard, ['token-1']);
    });

    test('does not repeat the token of now that an event has again', () async {
      listen();
      await pumpEventQueue();
      sdk.tokens.add('token-1');
      await pumpEventQueue();

      expect(heard, ['token-1']);
    });

    test('does not go back to an older token that answers later', () async {
      final answer = Completer<void>();
      sdk.delay = answer.future;
      listen();
      sdk.tokens.add('token-2');
      answer.complete();
      await pumpEventQueue();

      expect(heard, ['token-2']);
    });

    test('has no failure after a token that was faster', () async {
      final answer = Completer<void>();
      sdk
        ..delay = answer.future
        ..error = _sdk('apns-token-not-set');
      listen();
      sdk.tokens.add('token-1');
      answer.complete();
      await pumpEventQueue();

      expect(heard, ['token-1']);
    });

    test('an error of the SDK is an event, and the stream goes on', () async {
      listen();
      await pumpEventQueue();
      sdk.tokens
        ..addError(_sdk('odd'))
        ..add('token-2');
      await pumpEventQueue();

      expect(heard, ['token-1', 'unknown', 'token-2']);
    });

    test('stops with the listener, also before the first answer', () async {
      final answer = Completer<void>();
      sdk.delay = answer.future;
      final subscription = listen();
      await subscription.cancel();
      answer.complete();
      await pumpEventQueue();

      expect(heard, isEmpty);
      expect(sdk.tokens.hasListener, isFalse);
    });

    test('every listener gets the token of now', () async {
      listen();
      listen();
      await pumpEventQueue();

      expect(heard, ['token-1', 'token-1']);
    });
  });

  group('deleteToken', () {
    test('deletes it', () async {
      expect((await messaging.deleteToken()).isSuccess, isTrue);
      expect(sdk.calls, ['deleteToken']);
    });

    test('is unsupported on Windows', () async {
      runOn(TargetPlatform.windows);

      final result = await messaging.deleteToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.unsupportedPlatform);
      expect(sdk.calls, isEmpty);
    });

    test('fails without an address of Apple', () async {
      runOn(TargetPlatform.iOS);
      sdk.error = _sdk('apns-token-not-set');

      final result = await messaging.deleteToken();

      expect(result.errorOrNull?.code, MessagingErrorCode.apnsTokenMissing);
    });
  });
}
