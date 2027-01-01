import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart'
    show MultiFactorAssertionPlatform, PhoneMultiFactorGeneratorPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';

const _phone = PhoneMultiFactorInfo(
  displayName: null,
  enrollmentTimestamp: 1,
  factorId: 'phone',
  uid: 'f1',
  phoneNumber: '+*******2233',
);
const _totp = TotpMultiFactorInfo(
  enrollmentTimestamp: 2,
  factorId: 'totp',
  uid: 'f2',
);

/// Keeps the credentials that became a proof.
class _SpyGenerator extends PhoneMultiFactorGeneratorPlatform {
  final PhoneMultiFactorGeneratorPlatform _sdk =
      PhoneMultiFactorGeneratorPlatform.instance;
  final credentials = <PhoneAuthCredential>[];

  @override
  MultiFactorAssertionPlatform getAssertion(PhoneAuthCredential credential) {
    credentials.add(credential);
    return _sdk.getAssertion(credential);
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late StubAuth sdk;
  late StubResolver resolver;
  late WonzyAuth auth;
  late SecondFactorChallenge challenge;

  setUp(() {
    sdk = StubAuth();
    resolver = StubResolver(hints: const [_phone, _totp], script: sdk.script);
    auth = WonzyAuth(sdk);
    challenge = SecondFactorChallenge(resolver);
  });

  const phone = PhoneSecondFactor(_phone);
  const totp = TotpSecondFactor(_totp);
  final verification = PhoneVerification(verificationId: 'v1', resendToken: 42);

  Future<AuthResult<FireUser>> confirmSms(String code) =>
      auth.confirmSecondFactorSms(
        challenge,
        verification: verification,
        smsCode: code,
      );

  Future<AuthResult<FireUser>> confirmTotp(String code) =>
      auth.confirmSecondFactorTotp(challenge, factor: totp, code: code);

  /// Plays the part of the plugin that turns a code into a proof, and returns
  /// what it is asked.
  List<Object?> answerTotp() {
    const channel = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.firebase_auth_platform_interface.'
      'MultiFactorTotpHostApi.getAssertionForSignIn',
      StandardMessageCodec(),
    );
    final asked = <Object?>[];
    final messenger = binding.defaultBinaryMessenger
      ..setMockDecodedMessageHandler<Object?>(channel, (message) async {
        asked.add(message);
        return <Object?>['proof'];
      });
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(channel, null),
    );
    return asked;
  }

  test('a sign-in goes on with the challenge and the code of an SMS', () async {
    sdk.script.error = StubMultiFactorException(resolver);
    final first = await auth.signInWithEmail(
      email: 'a@example.com',
      password: 'secret1',
    );
    sdk.script.error = null;
    final challenge = first.errorOrNull!.secondFactor!;

    final sending = auth.sendSecondFactorCode(
      challenge,
      factor: challenge.factors.first as PhoneSecondFactor,
    );
    await pumpEventQueue();
    sdk.codeSent('v1', 42);
    final sent = await sending;
    final user = await auth.confirmSecondFactorSms(
      challenge,
      verification: sent.dataOrNull!,
      smsCode: '123456',
    );

    expect(user.dataOrNull, const FireUser(uid: 'u1'));
    expect(sdk.script.calls, [
      'signInWithEmail a@example.com secret1',
      'verifyPhoneNumber null null',
      'resolveSignIn',
    ]);
  });

  test('a proof of who is there goes on in the same way', () async {
    sdk.currentUser = StubUser(script: sdk.script);
    sdk.script.error = StubMultiFactorException(resolver);

    final first = await auth.reauthenticateWithCredential(
      FireCredential.email(email: 'a@example.com', password: 'secret1'),
    );
    sdk.script.error = null;
    final second = await auth.confirmSecondFactorSms(
      first.errorOrNull!.secondFactor!,
      verification: verification,
      smsCode: '123456',
    );

    expect(first.errorOrNull?.code, AuthErrorCode.secondFactorRequired);
    expect(second.isSuccess, isTrue);
  });

  group('sendSecondFactorCode', () {
    test('asks for the factor in the session of the sign-in', () async {
      unawaited(
        auth.sendSecondFactorCode(
          challenge,
          factor: phone,
          resend: verification,
        ),
      );
      await pumpEventQueue();

      expect(sdk.multiFactorInfo, same(_phone));
      expect(sdk.multiFactorSession, same(resolver.session));
      expect(sdk.script.calls, ['verifyPhoneNumber null 42']);
    });

    test('returns what goes wrong', () async {
      sdk.onVerifyPhoneNumber = () => sdk.verificationFailed(
        FirebaseAuthException(code: 'too-many-requests'),
      );

      final result = await auth.sendSecondFactorCode(challenge, factor: phone);

      expect(result.errorOrNull?.code, AuthErrorCode.tooManyRequests);
    });

    test('fails when Android sends no SMS, instead of waiting', () async {
      sdk.onVerifyPhoneNumber = () =>
          sdk.verificationCompleted(PhoneAuthProvider.credentialFromToken(7));

      final result = await auth.sendSecondFactorCode(challenge, factor: phone);

      expect(result.errorOrNull?.code, AuthErrorCode.unknown);
      expect(result.errorOrNull?.message, contains('without an SMS'));
    });
  });

  test('sendSecondFactorCode waits without a limit', () {
    fakeAsync((async) {
      AuthResult<PhoneVerification>? captcha;
      AuthResult<PhoneVerification>? sms;
      sdk.script.hangs = true;
      unawaited(
        auth
            .sendSecondFactorCode(challenge, factor: phone)
            .then((it) => captcha = it),
      );
      sdk.script.hangs = false;
      unawaited(
        auth
            .sendSecondFactorCode(challenge, factor: phone)
            .then((it) => sms = it),
      );

      async.elapse(const Duration(hours: 1));
      expect(captcha, isNull);
      expect(sms, isNull);

      sdk.codeSent('v1', 42);
      async.flushMicrotasks();
      expect(sms?.isSuccess, isTrue);
    });
  });

  test('verifyPhoneNumber is not for a second factor', () async {
    unawaited(auth.verifyPhoneNumber('+905551112233'));
    await pumpEventQueue();

    expect(sdk.multiFactorInfo, isNull);
    expect(sdk.multiFactorSession, isNull);
  });

  test('the code of the SMS becomes the proof', () async {
    final sdkGenerator = PhoneMultiFactorGeneratorPlatform.instance;
    final spy = _SpyGenerator();
    PhoneMultiFactorGeneratorPlatform.instance = spy;
    addTearDown(
      () => PhoneMultiFactorGeneratorPlatform.instance = sdkGenerator,
    );

    final result = await confirmSms('123456');

    expect(result.dataOrNull, const FireUser(uid: 'u1'));
    expect(
      spy.credentials.single,
      isA<PhoneAuthCredential>()
          .having((it) => it.verificationId, 'verificationId', 'v1')
          .having((it) => it.smsCode, 'smsCode', '123456'),
    );
    expect(resolver.assertion, isNotNull);
  });

  test('the code of an authenticator app becomes the proof', () async {
    final asked = answerTotp();

    final result = await confirmTotp('123456');

    expect(result.dataOrNull, const FireUser(uid: 'u1'));
    expect(asked, [
      ['f2', '123456'],
    ]);
    expect(resolver.assertion, isNotNull);
  });

  for (final (name, confirm) in [('SMS', confirmSms), ('TOTP', confirmTotp)]) {
    group('confirming with $name', () {
      setUp(answerTotp);

      test('fails for a wrong code, and works again after that', () async {
        sdk.script.error = FirebaseAuthException(
          code: 'invalid-verification-code',
        );
        final wrong = await confirm('000000');
        sdk.script.error = null;
        final right = await confirm('123456');

        expect(wrong.errorOrNull?.code, AuthErrorCode.invalidVerificationCode);
        expect(right.isSuccess, isTrue);
      });

      test('does not ask the SDK without a code', () async {
        final result = await confirm('');

        expect(result.errorOrNull?.code, AuthErrorCode.invalidVerificationCode);
        expect(sdk.script.calls, isEmpty);
      });
    });
  }

  test('confirming has a time limit', () {
    fakeAsync((async) {
      sdk.script.hangs = true;
      AuthResult<FireUser>? result;
      unawaited(confirmSms('123456').then((it) => result = it));

      async.elapse(const Duration(seconds: 15));

      expect(result?.errorOrNull?.code, AuthErrorCode.timeout);
    });
  });
}
