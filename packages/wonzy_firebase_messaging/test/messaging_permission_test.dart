import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';

import 'support/messaging_stubs.dart';

void main() {
  late StubMessaging sdk;
  late WonzyMessaging messaging;

  setUp(() {
    sdk = StubMessaging();
    messaging = WonzyMessaging(sdk);
  });

  Future<MessagingPermission?> permission() async =>
      (await messaging.getPermission()).dataOrNull;

  test('the state of the SDK has one meaning on all platforms', () async {
    const states = {
      AuthorizationStatus.authorized: MessagingPermission.granted,
      AuthorizationStatus.provisional: MessagingPermission.provisional,
      AuthorizationStatus.notDetermined: MessagingPermission.notAsked,
      AuthorizationStatus.deniedPermanently: MessagingPermission.blocked,
    };

    for (final MapEntry(key: status, value: expected) in states.entries) {
      sdk.status = status;
      expect(await permission(), expected, reason: status.name);
    }
  });

  group('after the user has refused', () {
    setUp(() => sdk.status = AuthorizationStatus.denied);

    test('Android can ask once more', () async {
      runOn(TargetPlatform.android);
      expect(await permission(), MessagingPermission.denied);
    });

    test('Apple platforms do not ask again', () async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        runOn(platform);
        expect(await permission(), MessagingPermission.blocked);
      }
    });

    test('browsers do not ask again, also the ones on Android', () async {
      runOn(TargetPlatform.android);
      runOnWeb();
      expect(await permission(), MessagingPermission.blocked);
    });
  });

  test('only granted and provisional let a notification through', () {
    expect(MessagingPermission.values.where((state) => state.isAllowed), [
      MessagingPermission.granted,
      MessagingPermission.provisional,
    ]);
  });

  test('reading the state does not ask the user', () async {
    expect((await messaging.getPermission()).isSuccess, isTrue);

    expect(sdk.calls, ['getNotificationSettings']);
  });

  group('requestPermission', () {
    test('returns what the user chose', () async {
      runOn(TargetPlatform.android);
      sdk
        ..status = AuthorizationStatus.notDetermined
        ..choice = AuthorizationStatus.denied;

      final result = await messaging.requestPermission();

      expect(result.dataOrNull, MessagingPermission.denied);
      expect(sdk.calls, ['requestPermission false']);
    });

    test('can ask for quiet notifications', () async {
      sdk.choice = AuthorizationStatus.provisional;

      final result = await messaging.requestPermission(provisional: true);

      expect(result.dataOrNull, MessagingPermission.provisional);
      expect(sdk.calls, ['requestPermission true']);
    });

    test('waits for the user without a limit', () {
      fakeAsync((async) {
        sdk.delay = Completer<void>().future;
        MessagingResult<MessagingPermission>? result;
        unawaited(
          messaging.requestPermission().then((value) => result = value),
        );

        async.elapse(const Duration(hours: 1));

        expect(result, isNull);
      });
    });

    test('a second call while the dialog is open gets its answer', () async {
      // Android fails when it is asked twice at the same time.
      final dialog = Completer<void>();
      sdk.delay = dialog.future;
      final answers = [
        messaging.requestPermission(),
        messaging.requestPermission(),
      ];
      dialog.complete();

      for (final answer in await Future.wait(answers)) {
        expect(answer.dataOrNull, MessagingPermission.granted);
      }
      expect(sdk.calls, hasLength(1));

      expect((await messaging.requestPermission()).isSuccess, isTrue);
      expect(sdk.calls, hasLength(2));
    });

    test(
      'two objects and both kinds share the one dialog of Android',
      () async {
        runOn(TargetPlatform.android);
        final answers = await Future.wait([
          messaging.requestPermission(),
          messaging.requestPermission(provisional: true),
          WonzyMessaging(sdk).requestPermission(),
        ]);

        expect(answers.map((answer) => answer.dataOrNull).toSet(), {
          MessagingPermission.granted,
        });
        expect(sdk.calls, hasLength(1));
      },
    );

    test('a quiet request is another one on Apple platforms', () async {
      runOn(TargetPlatform.iOS);
      await Future.wait([
        messaging.requestPermission(provisional: true),
        messaging.requestPermission(),
      ]);

      expect(sdk.calls, ['requestPermission true', 'requestPermission false']);
    });

    test('is not an error on macOS after the user has refused', () async {
      runOn(TargetPlatform.macOS);
      sdk
        ..status = AuthorizationStatus.denied
        ..error = FirebaseException(plugin: 'firebase_messaging');

      final result = await messaging.requestPermission();

      expect(result.dataOrNull, MessagingPermission.blocked);
    });

    test('keeps an error that has nothing to do with a refusal', () async {
      runOn(TargetPlatform.macOS);
      sdk
        ..status = AuthorizationStatus.denied
        ..error = StateError('odd');

      final result = await messaging.requestPermission();

      expect(result.errorOrNull?.code, MessagingErrorCode.unknown);
    });

    test('is an error when the user did not refuse', () async {
      sdk
        ..status = AuthorizationStatus.notDetermined
        ..error = FirebaseException(
          plugin: 'firebase_messaging',
          message: 'Unable to detect current Android Activity.',
        );

      final result = await messaging.requestPermission();

      expect(result.errorOrNull?.code, MessagingErrorCode.unknown);
    });
  });

  group('where there are no push messages', () {
    test('Windows and Linux do not claim that they are allowed', () async {
      for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
        runOn(platform);
        for (final result in [
          await messaging.getPermission(),
          await messaging.requestPermission(),
        ]) {
          expect(
            result.errorOrNull?.code,
            MessagingErrorCode.unsupportedPlatform,
          );
        }
      }
      expect(sdk.calls, isEmpty);
    });

    test('a browser without them says so instead of an odd error', () async {
      runOnWeb();
      sdk
        ..isBrowserSupported = false
        ..error = StateError('Notification is not defined');

      final result = await messaging.requestPermission();

      expect(result.errorOrNull?.code, MessagingErrorCode.unsupportedPlatform);
    });

    test('a browser that has them keeps the error', () async {
      runOnWeb();
      sdk.error = StateError('odd');

      final result = await messaging.requestPermission();

      expect(result.errorOrNull?.code, MessagingErrorCode.unknown);
    });
  });
}
