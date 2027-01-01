// The code of doc/auth.md, compiled and run.
//
// The code prints, as examples do.
// ignore_for_file: avoid_print

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';
import '../support/snippets.dart';

/// Somebody who has signed in long ago.
class _StaleUser extends StubUser {
  _StaleUser({super.email}) {
    script.error = FirebaseAuthException(code: 'requires-recent-login');
  }

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) {
    script.error = null;
    return super.reauthenticateWithCredential(credential);
  }
}

const _phone = PhoneMultiFactorInfo(
  displayName: 'Work phone',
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

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const email = 'a@example.com';
  const password = 'secret1';
  const phoneNumber = '+905551112233';
  late StubAuth sdk;
  late WonzyAuth auth;

  setUp(() {
    sdk = StubAuth();
    auth = WonzyAuth(sdk);
  });

  test('every block is in this file', () {
    expectSnippets('doc/auth.md', sources: ['test/auth/guide_test.dart']);
  });

  test('the code that needs an app gets as far as asking for it', () {
    final asksForAnApp = throwsA(isA<FirebaseException>());
    expect(() async {
      final auth = WonzyAuth(FirebaseAuth.instance);
      final result = await auth.signInWithEmail(
        email: email,
        password: password,
      );
      return result;
    }, asksForAnApp);
    expect(() {
      final patient = WonzyAuth(
        FirebaseAuth.instance,
        config: const AuthConfig(throttle: SignInThrottle()),
      );
      return patient;
    }, asksForAnApp);
  });

  test('tells who is there', () async {
    sdk.currentUser = StubUser(displayName: 'Ada');
    await expectLater(() async {
      auth.watchUser().listen((result) {
        switch (result) {
          case FireSuccess(data: final user?):
            print('Hello ${user.displayName}');
          case FireSuccess():
            print('Nobody is signed in.');
          case FireFailure(:final error):
            print('We do not know: ${error.code.name}');
        }
      });
      await pumpEventQueue();
    }, prints('Hello Ada\n'));
  });

  test('has a text for every failure', () async {
    Future<String> signIn() async {
      final result = await auth.signInWithEmail(
        email: email,
        password: password,
      );
      final text = switch (result) {
        FireSuccess(:final data) => 'Hello ${data.email}',
        FireFailure(:final error) => switch (error.code) {
          AuthErrorCode.invalidCredentials =>
            'The address or the password is wrong.',
          AuthErrorCode.tooManyRequests => 'Too many attempts. Please wait.',
          AuthErrorCode.unavailable ||
          AuthErrorCode.timeout => 'You seem to be offline.',
          _ => 'Something went wrong. Please try again.',
        },
      };
      return text;
    }

    sdk.nextUser = StubUser(email: email);
    expect(await signIn(), 'Hello a@example.com');
    for (final code in ['user-not-found', 'wrong-password']) {
      sdk.script.error = FirebaseAuthException(code: code);
      expect(await signIn(), 'The address or the password is wrong.');
    }
  });

  test('signs in with a provider', () async {
    const idToken = 'token';
    final google = await auth.signInWithProvider(FireProvider.google());
    expect(google.isSuccess, isTrue);
    final credential = FireCredential.google(idToken: idToken);
    final withPlugin = await auth.signInWithCredential(credential);
    expect(withPlugin.isSuccess, isTrue);
  });

  test('deletes an account after asking again', () async {
    final user = _StaleUser(email: email);
    sdk.currentUser = user;
    final calls = user.script.calls;

    var deleted = await auth.deleteAccount();
    if (deleted.errorOrNull?.code == AuthErrorCode.requiresRecentLogin) {
      final proof = FireCredential.email(email: email, password: password);
      final proved = await auth.reauthenticateWithCredential(proof);
      if (proved.isSuccess) deleted = await auth.deleteAccount();
    }

    expect(deleted.isSuccess, isTrue);
    expect(calls, hasLength(3));
  });

  Future<String> askForCode() async => '123456';

  Future<String?> register() async {
    final registered = await auth.registerWithEmail(
      email: email,
      password: password,
    );
    final problem = switch (registered.errorOrNull?.code) {
      null => null,
      AuthErrorCode.invalidEmail => 'This is not an email address.',
      AuthErrorCode.weakPassword => 'Please choose a longer password.',
      AuthErrorCode.invalidCredentials =>
        'We could not create this account. If you have one, sign in.',
      _ => 'Something went wrong. Please try again.',
    };
    if (registered.isSuccess) {
      final sent = await auth.sendEmailVerification();
      if (sent.isSuccess) print('Open the link that we have sent to you.');
    }
    return problem;
  }

  test('registers and sends the email', () async {
    final user = StubUser(email: email);
    sdk.nextUser = user;
    await expectLater(
      () async => expect(await register(), isNull),
      prints('Open the link that we have sent to you.\n'),
    );
    expect(user.script.calls, ['sendEmailVerification']);
  });

  test('registering does not tell that the address is taken', () async {
    for (final (code, text) in [
      ('invalid-email', 'This is not an email address.'),
      ('weak-password', 'Please choose a longer password.'),
      (
        'email-already-in-use',
        'We could not create this account. If you have one, sign in.',
      ),
    ]) {
      sdk.script.error = FirebaseAuthException(code: code);
      expect(await register(), text);
    }
  });

  test('sees that the address is verified', () async {
    sdk.currentUser = StubUser(email: email)
      ..onReload = () {
        sdk.currentUser = StubUser(email: email, emailVerified: true);
      };
    await expectLater(() async {
      final now = await auth.reload();
      if (now.dataOrNull?.isEmailVerified ?? false) {
        print('Your address is verified.');
      }
    }, prints('Your address is verified.\n'));
  });

  test('a reset does not tell whether there is an account', () async {
    for (final error in [null, FirebaseAuthException(code: 'user-not-found')]) {
      sdk.script.error = error;
      await expectLater(() async {
        final sent = await auth.sendPasswordReset(email);
        if (sent.isSuccess) {
          print('If there is an account, we have sent a link to it.');
        }
      }, prints('If there is an account, we have sent a link to it.\n'));
    }
  });

  test('has guests', () async {
    sdk.nextUser = StubUser(isAnonymous: true);
    final guest = await auth.signInAnonymously();
    expect(guest.dataOrNull?.isAnonymous, isTrue);
  });

  test('a closed window needs no text, a blocked one does', () async {
    Future<void> signIn() async {
      final google = await auth.signInWithProvider(FireProvider.google());
      if (google case FireFailure(:final error)) {
        final hint = switch (error.code) {
          AuthErrorCode.cancelled => null, // The user closed it. Say nothing.
          AuthErrorCode.popupBlocked => 'Please allow pop-ups for this page.',
          AuthErrorCode.accountExistsWithDifferentCredential =>
            'Sign in as you did before. You can add Google afterwards.',
          _ => 'Something went wrong. Please try again.',
        };
        if (hint != null) print(hint);
      }
    }

    for (final (code, text) in [
      ('popup-closed-by-user', ''),
      ('popup-blocked', 'Please allow pop-ups for this page.\n'),
      (
        'account-exists-with-different-credential',
        'Sign in as you did before. You can add Google afterwards.\n',
      ),
    ]) {
      sdk.script.error = FirebaseAuthException(code: code);
      await expectLater(signIn, prints(text));
    }
  });

  group('with a phone', () {
    Future<void> signIn() async {
      switch (await auth.verifyPhoneNumber('+905551112233')) {
        case FireSuccess(data: final verification):
          final code = await askForCode(); // A screen of your app.
          final user = await auth.signInWithCredential(
            verification.withCode(code),
          );
          if (user.errorOrNull?.code == AuthErrorCode.invalidVerificationCode) {
            print('The code is wrong.');
          }
        case FireFailure(:final error):
          print(
            error.code == AuthErrorCode.invalidPhoneNumber
                ? 'Please begin with the code of your country, such as +90.'
                : 'We could not send the message.',
          );
      }
    }

    test('signs in with the code', () async {
      sdk.onVerifyPhoneNumber = () => sdk.codeSent('v1', 42);
      await expectLater(signIn, prints(''));
      expect(sdk.script.calls.last, 'signInWithCredential phone');
    });

    test('tells about a wrong code', () async {
      sdk.onVerifyPhoneNumber = () {
        sdk.codeSent('v1', 42);
        sdk.script.error = FirebaseAuthException(
          code: 'invalid-verification-code',
        );
      };
      await expectLater(signIn, prints('The code is wrong.\n'));
    });

    test('tells about a wrong number', () async {
      sdk.onVerifyPhoneNumber = () => sdk.verificationFailed(
        FirebaseAuthException(code: 'invalid-phone-number'),
      );
      await expectLater(
        signIn,
        prints('Please begin with the code of your country, such as +90.\n'),
      );
    });

    test('sends the message again', () async {
      final verification = PhoneVerification(
        verificationId: 'v1',
        resendToken: 42,
      );
      sdk.onVerifyPhoneNumber = () => sdk.codeSent('v2', 43);
      final second = await auth.verifyPhoneNumber(
        phoneNumber,
        resend: verification,
      );
      expect(second.dataOrNull?.verificationId, 'v2');
      expect(sdk.script.calls, ['verifyPhoneNumber $phoneNumber 42']);
    });
  });

  test('changes the ways to sign in', () async {
    final user = StubUser(isAnonymous: true);
    sdk.currentUser = user;
    final linked = await auth.linkWithCredential(
      FireCredential.email(email: email, password: password),
    );
    final withGoogle = await auth.linkWithProvider(FireProvider.google());
    final without = await auth.unlink('google.com');
    expect([linked, withGoogle, without].map((r) => r.isSuccess), [
      true,
      true,
      true,
    ]);
    expect(user.script.calls, [
      'linkWithCredential password',
      'linkWithProvider google.com',
      'unlink google.com',
    ]);
  });

  test('changes the password and the address', () async {
    const newPassword = 'secret2';
    const newEmail = 'b@example.com';
    final user = StubUser(email: email);
    sdk.currentUser = user;
    await expectLater(() async {
      final changed = await auth.changePassword(newPassword);
      final asked = await auth.requestEmailChange(newEmail);
      if (asked.isSuccess) {
        print('Open the link that we have sent to the new address.');
      }
      expect(changed.isSuccess, isTrue);
    }, prints('Open the link that we have sent to the new address.\n'));
    expect(user.script.calls, [
      'updatePassword secret2',
      'verifyBeforeUpdateEmail b@example.com',
    ]);
  });

  group('with a second factor', () {
    Future<AuthResult<FireUser>> signInWithTwoSteps() async {
      final first = await auth.signInWithEmail(
        email: email,
        password: password,
      );
      final challenge = first.errorOrNull?.secondFactor;
      if (challenge == null) return first;
      // With more than one factor, let the user choose.
      switch (challenge.factors.first) {
        case final PhoneSecondFactor factor:
          print('We send a message to ${factor.phoneNumber}.');
          switch (await auth.sendSecondFactorCode(challenge, factor: factor)) {
            case FireSuccess(data: final verification):
              return auth.confirmSecondFactorSms(
                challenge,
                verification: verification,
                smsCode: await askForCode(),
              );
            case FireFailure(:final error):
              return FireFailure(error);
          }
        case final TotpSecondFactor factor:
          return auth.confirmSecondFactorTotp(
            challenge,
            factor: factor,
            code: await askForCode(), // From the authenticator app.
          );
      }
    }

    test('needs one step without it', () async {
      final user = await signInWithTwoSteps();
      expect(user.isSuccess, isTrue);
      expect(sdk.script.calls, ['signInWithEmail $email $password']);
    });

    test('goes on with an SMS', () async {
      final resolver = StubResolver(hints: const [_phone]);
      sdk.script.error = StubMultiFactorException(resolver);
      await expectLater(() async {
        final signingIn = signInWithTwoSteps();
        sdk.script.error = null;
        await pumpEventQueue();
        sdk.codeSent('v1', 42);
        expect((await signingIn).isSuccess, isTrue);
      }, prints('We send a message to +*******2233.\n'));
      expect(resolver.script.calls, ['resolveSignIn']);
      expect(sdk.multiFactorInfo, same(_phone));
    });

    test('goes on with an authenticator app', () async {
      const channel = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.firebase_auth_platform_interface.'
        'MultiFactorTotpHostApi.getAssertionForSignIn',
        StandardMessageCodec(),
      );
      final sent = <Object?>[];
      final messenger = binding.defaultBinaryMessenger
        ..setMockDecodedMessageHandler<Object?>(channel, (message) async {
          sent.add(message);
          return <Object?>['proof'];
        });
      addTearDown(
        () => messenger.setMockDecodedMessageHandler<Object?>(channel, null),
      );
      final resolver = StubResolver(hints: const [_totp]);
      sdk.script.error = StubMultiFactorException(resolver);
      expect((await signInWithTwoSteps()).isSuccess, isTrue);
      expect(resolver.script.calls, ['resolveSignIn']);
      expect(sent.single, ['f2', '123456']);
    });
  });

  test('reads the role', () async {
    sdk.currentUser = StubUser(claims: const {'admin': true, 'level': 3});
    await expectLater(() async {
      final claims = (await auth.getClaims()).dataOrNull;
      if (claims?.isTrue('admin') ?? false) {
        print('You can see the admin page.');
      }
      final level = claims?.value<num>('level');
      expect(level, 3);
    }, prints('You can see the admin page.\n'));
  });

  test('signs out, also when nobody is there', () async {
    sdk.currentUser = StubUser();
    final signedOut = await auth.signOut();
    expect(signedOut.isSuccess, isTrue);
    expect(auth.currentUser, isNull);
    expect((await auth.signOut()).isSuccess, isTrue);
  });

  test('has settings', () async {
    final reported = <Object?>[];
    void report(Object? error, StackTrace? stackTrace) => reported.add(error);
    final firebaseAuth = sdk;
    final withSettings = WonzyAuth(
      firebaseAuth,
      config: AuthConfig(
        timeout: const Duration(seconds: 20),
        onUnexpectedError: (error) => report(error, error.stackTrace),
      ),
    );
    final bug = FirebaseAuthException(code: 'operation-not-allowed');
    sdk.script.error = bug;
    final result = await withSettings.signInAnonymously();
    expect(result.errorOrNull?.code, AuthErrorCode.misconfigured);
    expect((reported.single! as AuthError).cause, bug);
  });
}
