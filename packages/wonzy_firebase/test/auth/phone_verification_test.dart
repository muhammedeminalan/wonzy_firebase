import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/auth_platform.dart';

import '../support/auth_stubs.dart';

const _number = '+905551112233';

void main() {
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    sdk = StubAuth();
    auth = WonzyAuth(sdk);
    // Tests run as Android by default, and this makes it visible.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  /// Starts a verification and lets the SDK report [event].
  Future<AuthResult<PhoneVerification>> start(void Function() event) async {
    final result = auth.verifyPhoneNumber(_number);
    await pumpEventQueue();
    event();
    return result;
  }

  final instant = PhoneAuthProvider.credentialFromToken(7);

  test('a sent SMS gives a credential for the typed code', () async {
    final result = await start(() => sdk.codeSent('v1', 42));

    final credential = result.dataOrNull?.withCode('123456').nativeCredential;
    expect(
      credential,
      isA<PhoneAuthCredential>()
          .having((it) => it.verificationId, 'verificationId', 'v1')
          .having((it) => it.smsCode, 'smsCode', '123456'),
    );
    expect(sdk.script.calls, ['verifyPhoneNumber $_number null']);
  });

  test('another SMS needs the token of the first one', () async {
    final first = await start(() => sdk.codeSent('v1', 42));
    unawaited(auth.verifyPhoneNumber(_number, resend: first.dataOrNull));
    await pumpEventQueue();

    expect(sdk.script.calls.last, 'verifyPhoneNumber $_number 42');
  });

  group('automatic', () {
    test('is the credential when Android reads the SMS', () async {
      final result = await start(() => sdk.codeSent('v1', 42));
      sdk.verificationCompleted(instant);

      final credential = await result.dataOrNull!.automatic;

      expect(credential?.nativeCredential, same(instant));
    });

    test('is null when Android gives up, also when it is late', () async {
      final result = await start(() => sdk.codeSent('v1', 42));
      sdk
        ..codeAutoRetrievalTimeout('v1')
        ..verificationCompleted(instant);

      expect(await result.dataOrNull!.automatic, isNull);
    });

    test('is pending on Android until then', () async {
      var isDone = false;
      final result = await start(() => sdk.codeSent('v1', 42));
      unawaited(result.dataOrNull!.automatic.then((_) => isDone = true));
      await pumpEventQueue();

      expect(isDone, isFalse);
    });

    test('is null at once on iOS, which never reports it', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final result = await start(() => sdk.codeSent('v1', null));

      expect(await result.dataOrNull!.automatic, isNull);
    });

    test('is null at once in a browser on Android', () async {
      debugIsWebOverride = true;
      addTearDown(() => debugIsWebOverride = null);
      final result = await start(() => sdk.codeSent('v1', null));

      expect(await result.dataOrNull!.automatic, isNull);
    });

    test('is null by default in a verification of a test', () async {
      expect(await PhoneVerification(verificationId: 'v1').automatic, isNull);
    });
  });

  test('a number that Android knows needs no SMS and no code', () async {
    final result = await start(() => sdk.verificationCompleted(instant));

    final verification = result.dataOrNull!;
    expect(verification.verificationId, isNull);
    expect(verification.withCode('').nativeCredential, same(instant));
    expect((await verification.automatic)?.nativeCredential, same(instant));
  });

  group('fails', () {
    final error = FirebaseAuthException(code: 'invalid-phone-number');

    test('when the SDK reports it', () async {
      final result = await start(() => sdk.verificationFailed(error));

      expect(result.errorOrNull?.code, AuthErrorCode.invalidPhoneNumber);
      expect(result.errorOrNull?.cause, same(error));
    });

    test('with a stack trace, although the SDK gives none', () async {
      expect(error.stackTrace, isNull);

      final result = await start(() => sdk.verificationFailed(error));

      expect(
        '${result.errorOrNull?.stackTrace}',
        contains('phone_verification'),
      );
    });

    test('when the SDK reports it before it returns', () async {
      sdk.onVerifyPhoneNumber = () => sdk.verificationFailed(error);

      final result = await auth.verifyPhoneNumber(_number);

      expect(result.errorOrNull?.code, AuthErrorCode.invalidPhoneNumber);
    });

    test('when the platform cannot do it', () async {
      sdk.script.error = UnimplementedError('not on macOS');

      final result = await auth.verifyPhoneNumber(_number);

      expect(result.errorOrNull?.code, AuthErrorCode.unsupportedPlatform);
    });

    test('for an empty number, without asking the SDK', () async {
      final result = await auth.verifyPhoneNumber('');

      expect(result.errorOrNull?.code, AuthErrorCode.invalidPhoneNumber);
      expect(sdk.script.calls, isEmpty);
    });
  });

  test('waits without a limit, for a reCAPTCHA and for the SMS', () {
    fakeAsync((async) {
      AuthResult<PhoneVerification>? captcha;
      AuthResult<PhoneVerification>? sms;
      sdk.script.hangs = true;
      unawaited(auth.verifyPhoneNumber(_number).then((it) => captcha = it));
      sdk.script.hangs = false;
      unawaited(auth.verifyPhoneNumber(_number).then((it) => sms = it));

      async.elapse(const Duration(hours: 1));
      expect(captcha, isNull);
      expect(sms, isNull);

      sdk.codeSent('v1', 42);
      async.flushMicrotasks();
      expect(sms?.isSuccess, isTrue);
    });
  });

  test('later events change nothing', () async {
    final result = await start(() => sdk.codeSent('v1', 42));
    sdk
      ..codeSent('v2', 43)
      ..verificationFailed(FirebaseAuthException(code: 'internal-error'));

    expect(result.dataOrNull?.verificationId, 'v1');
    expect(await result.dataOrNull!.automatic, isNull);
  });
}
