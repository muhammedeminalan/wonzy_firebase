import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/auth/auth_claims.dart';
import 'package:wonzy_firebase/src/auth/auth_config.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/auth/auth_error_mapper.dart';
import 'package:wonzy_firebase/src/auth/auth_guard.dart';
import 'package:wonzy_firebase/src/auth/fire_credential.dart';
import 'package:wonzy_firebase/src/auth/fire_provider.dart';
import 'package:wonzy_firebase/src/auth/fire_user.dart';
import 'package:wonzy_firebase/src/auth/phone_verification.dart';
import 'package:wonzy_firebase/src/auth/second_factor.dart';
import 'package:wonzy_firebase/src/auth/sign_in_throttle.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// Firebase Authentication with typed results.
///
/// ```dart
/// final auth = WonzyAuth(FirebaseAuth.instance);
/// ```
///
/// No method throws for something that can happen in normal use: it returns a
/// [FireFailure]. The doc comment of each [AuthErrorCode] says what to show.
///
/// A call that fails with [AuthErrorCode.timeout] may still get through later.
/// [watchUser] then reports the new state.
final class WonzyAuth {
  /// Wraps [nativeAuth]. Create one and share it.
  ///
  /// The [clock] tells the time. Replace it to test the lock of a
  /// `SignInThrottle`. Throws an [ArgumentError] when [config] cannot work.
  WonzyAuth(
    this.nativeAuth, {
    AuthConfig config = const AuthConfig(),
    FireClock clock = systemClock,
  }) : _guard = AuthGuard(config),
       _lock = SignInLock(config.throttle, clock) {
    checkAuthConfig(config);
  }

  /// The instance of the SDK, for what this package does not cover.
  ///
  /// Its calls throw a [FirebaseAuthException] instead of returning a failure.
  final FirebaseAuth nativeAuth;

  final AuthGuard _guard;
  final SignInLock _lock;

  /// Who is signed in right now, or `null`.
  ///
  /// Use [watchUser] to follow changes.
  FireUser? get currentUser => _fireUserOrNull(nativeAuth.currentUser);

  /// Who is signed in, now and after every change.
  ///
  /// Starts with the current state. `null` means that nobody is signed in. A
  /// change of the account, such as a new name or a verified address, comes
  /// through after this device has heard of it. A new id token alone is not a
  /// change.
  ///
  /// An error of the SDK is a failure event, and the stream goes on. Each
  /// listener has its own subscription to the SDK, which ends with it, so the
  /// same stream can be listened to again.
  @useResult
  Stream<AuthResult<FireUser?>> watchUser() => Stream.multi((controller) {
    final changes = nativeAuth
        .userChanges()
        .transform(
          StreamTransformer<User?, AuthResult<FireUser?>>.fromHandlers(
            handleData: (user, sink) =>
                sink.add(FireSuccess(_fireUserOrNull(user))),
            handleError: (error, stackTrace, sink) =>
                sink.add(_guard.failure(error, stackTrace)),
          ),
        )
        .distinct();
    unawaited(controller.addStream(changes).whenComplete(controller.close));
  });

  /// Creates an account with [email] and [password], and signs it in.
  ///
  /// Fails with [AuthErrorCode.invalidCredentials] when the address is taken,
  /// with [AuthErrorCode.weakPassword] or with [AuthErrorCode.invalidEmail].
  /// Needs the network.
  ///
  /// The code is the one of a wrong password, so that no message of the app
  /// tells by accident who has an account: show the text from its doc comment.
  /// That does not stop somebody who tries addresses by registering, because a
  /// success says that the address was free. App Check and the quotas of
  /// Firebase slow that down.
  @useResult
  Future<AuthResult<FireUser>> registerWithEmail({
    required String email,
    required String password,
  }) async {
    // Android answers an empty text with an error that says nothing.
    if (email.isEmpty) return const FireFailure(_noEmail);
    if (password.isEmpty) return const FireFailure(_noNewPassword);
    return _signIn(
      () => nativeAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      ),
    );
  }

  /// Signs in with [email] and [password].
  ///
  /// Fails with [AuthErrorCode.invalidCredentials] for a wrong password and for
  /// an unknown address alike, with [AuthErrorCode.userDisabled], with
  /// [AuthErrorCode.tooManyRequests], or with [AuthErrorCode.lockedOut] when
  /// [AuthConfig.throttle] is set. Needs the network.
  @useResult
  Future<AuthResult<FireUser>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (email.isEmpty) return const FireFailure(_noEmail);
    if (password.isEmpty) return const FireFailure(_noPassword);
    return _lock.guard(
      email,
      () => _signIn(
        () => nativeAuth.signInWithEmailAndPassword(
          email: email,
          password: password,
        ),
      ),
    );
  }

  /// Signs in a guest, who has an id but no way to prove who they are.
  ///
  /// Returns the same guest when one is signed in already, and replaces any
  /// other user. Signing out loses the account for good. Needs the network.
  /// Works on every platform.
  @useResult
  Future<AuthResult<FireUser>> signInAnonymously() =>
      _signIn(nativeAuth.signInAnonymously);

  /// Opens the window of [provider] and signs in with the account that the user
  /// chooses. Creates the account at the first time.
  ///
  /// | | Android | iOS | macOS | Web | Windows |
  /// |---|---|---|---|---|---|
  /// | Google | browser (1) | browser (1, 2) | no | pop-up | no |
  /// | Apple | browser | system dialog | system dialog | pop-up | no |
  ///
  /// 1. The Firebase documentation only describes the `google_sign_in` plugin
  ///    here, which shows the accounts of the device. Prefer it, and pass its
  ///    token to [signInWithCredential].
  /// 2. On iOS the SDK loses the code of what goes wrong after the window has
  ///    closed, for every provider but Apple. A disabled account, no network
  ///    and a second factor are all [AuthErrorCode.unknown] there, so nobody
  ///    with a second factor can sign in this way. Only
  ///    [AuthErrorCode.accountExistsWithDifferentCredential] keeps its code.
  ///    [signInWithCredential] does not have this problem.
  ///
  /// Where the table says no, it fails with
  /// [AuthErrorCode.unsupportedPlatform], and [signInWithCredential] still
  /// works. Setup: https://firebase.google.com/docs/auth/flutter/federated-auth
  ///
  /// Fails with [AuthErrorCode.cancelled] when the user closes the window, with
  /// [AuthErrorCode.accountExistsWithDifferentCredential], with
  /// [AuthErrorCode.popupBlocked] on the web, or with
  /// [AuthErrorCode.misconfigured]. There is no time limit, because it waits
  /// for the user. Needs the network.
  ///
  /// Disable the button while this runs. On iOS and macOS, a second call for
  /// Apple fails while the dialog of the first one is open, with the same
  /// [AuthErrorCode.misconfigured] as a provider that is not enabled.
  @experimental
  @useResult
  Future<AuthResult<FireUser>> signInWithProvider(FireProvider provider) =>
      _guard.runWithUser(
        () async => _userOf(
          await askProvider(
            provider,
            popup: nativeAuth.signInWithPopup,
            native: nativeAuth.signInWithProvider,
          ),
        ),
      );

  /// Signs in with a token that the app holds already. Creates the account at
  /// the first time. Works on every platform.
  ///
  /// Fails with [AuthErrorCode.invalidCredentials] when the token has expired
  /// or is for another app, with [AuthErrorCode.invalidVerificationCode] for a
  /// wrong code from an SMS, or with
  /// [AuthErrorCode.accountExistsWithDifferentCredential]. Needs the network.
  @useResult
  Future<AuthResult<FireUser>> signInWithCredential(
    FireCredential credential,
  ) async {
    if (problemOf(credential) case final problem?) return FireFailure(problem);
    return _checkingPassword(
      credential,
      () => _signIn(
        () => nativeAuth.signInWithCredential(credential.nativeCredential),
      ),
    );
  }

  /// Sends an SMS with a code to [phoneNumber], which needs its country code,
  /// for example `+905551112233`.
  ///
  /// ```dart
  /// switch (await auth.verifyPhoneNumber('+905551112233')) {
  ///   case FireSuccess(data: final verification):
  ///     final code = await askForCode(); // A screen of your app.
  ///     await auth.signInWithCredential(verification.withCode(code));
  ///   case FireFailure(:final error):
  ///     showError(error.code);
  /// }
  /// ```
  ///
  /// The credential can also be linked to the signed-in user. To send another
  /// SMS to the same number, pass the earlier verification as [resend]:
  /// without it, Android sends none for a while.
  ///
  /// Works on Android, on iOS, and on the web with an invisible reCAPTCHA. On
  /// macOS and Windows it fails with [AuthErrorCode.unsupportedPlatform].
  /// Setup: https://firebase.google.com/docs/auth/flutter/phone-auth
  ///
  /// Fails with [AuthErrorCode.invalidPhoneNumber], with
  /// [AuthErrorCode.tooManyRequests], or with [AuthErrorCode.misconfigured]
  /// when the app cannot prove that it is the real one. There is no time limit,
  /// because a reCAPTCHA can wait for the user. Needs the network, and an SMS
  /// can cost money: https://firebase.google.com/pricing
  @experimental
  @useResult
  Future<AuthResult<PhoneVerification>> verifyPhoneNumber(
    String phoneNumber, {
    PhoneVerification? resend,
  }) async {
    if (phoneNumber.isEmpty) return const FireFailure(_noPhoneNumber);
    return _guard.runWithUser(
      () => verifyPhone(
        nativeAuth,
        phoneNumber: phoneNumber,
        resendToken: resend?.resendToken,
      ),
    );
  }

  /// Sends an SMS for the second step of a sign-in: see
  /// [SecondFactorChallenge]. Pass the code to [confirmSecondFactorSms].
  ///
  /// Let the user type the code. [PhoneVerification.automatic] is for a first
  /// step only, because the SDK does not accept its credential here.
  ///
  /// [resend], the platforms, the time limit and the failures are those of
  /// [verifyPhoneNumber]. Also fails with [AuthErrorCode.unknown] when Android
  /// verifies the number without an SMS, which the SDK does not accept here:
  /// offer another factor then. Needs the network, and an SMS can cost money.
  @experimental
  @useResult
  Future<AuthResult<PhoneVerification>> sendSecondFactorCode(
    SecondFactorChallenge challenge, {
    required PhoneSecondFactor factor,
    PhoneVerification? resend,
  }) => _guard.runWithUser(() async {
    final sent = await verifyPhone(
      nativeAuth,
      challenge: challenge,
      factor: factor,
      resendToken: resend?.resendToken,
    );
    if (sent.verificationId == null) {
      throw StateError(
        'Android verified the number without an SMS, and the SDK does not '
        'accept that as a second factor.',
      );
    }
    return sent;
  });

  /// Ends the second step of a sign-in with the [smsCode] of a [verification]
  /// from [sendSecondFactorCode], and signs the user in.
  ///
  /// Fails with [AuthErrorCode.invalidVerificationCode] for a wrong code. The
  /// user can try again with the same [challenge]. When the right code fails as
  /// well, the sign-in has expired: start again with the first step. Needs the
  /// network.
  @experimental
  @useResult
  Future<AuthResult<FireUser>> confirmSecondFactorSms(
    SecondFactorChallenge challenge, {
    required PhoneVerification verification,
    required String smsCode,
  }) => _confirmSecondFactor(
    challenge,
    code: smsCode,
    proof: () async => PhoneMultiFactorGenerator.getAssertion(
      verification.withCode(smsCode).nativeCredential as PhoneAuthCredential,
    ),
  );

  /// Ends the second step of a sign-in with the [code] that the authenticator
  /// app shows for [factor], and signs the user in.
  ///
  /// Works on Android, on iOS, on macOS and on the web. Fails like
  /// [confirmSecondFactorSms]. Needs the network.
  @experimental
  @useResult
  Future<AuthResult<FireUser>> confirmSecondFactorTotp(
    SecondFactorChallenge challenge, {
    required TotpSecondFactor factor,
    required String code,
  }) => _confirmSecondFactor(
    challenge,
    code: code,
    proof: () => TotpMultiFactorGenerator.getAssertionForSignIn(
      factor.nativeFactor.uid,
      code,
    ),
  );

  Future<AuthResult<FireUser>> _confirmSecondFactor(
    SecondFactorChallenge challenge, {
    required String code,
    required Future<MultiFactorAssertion> Function() proof,
  }) async {
    if (code.isEmpty) return const FireFailure(emptyCode);
    return _signIn(
      () async => challenge.nativeResolver.resolveSignIn(await proof()),
    );
  }

  /// Sends the signed-in user an email with a link that verifies the address.
  ///
  /// Nothing tells this device when the user opens the link: call [reload] when
  /// the user says so, or when the app comes back to the front.
  ///
  /// Fails with [AuthErrorCode.tooManyRequests] when called too often, so let
  /// the user wait before sending another one. Needs the network.
  @useResult
  Future<AuthResult<void>> sendEmailVerification() =>
      _withUser((user) => user.sendEmailVerification());

  /// Asks the server for the current state of the signed-in user, for example
  /// whether the address is verified by now.
  ///
  /// Security Rules read the id token instead, which keeps its old content for
  /// up to an hour: call [getClaims] with `forceRefresh: true` as well when a
  /// rule depends on the change. Needs the network.
  @useResult
  Future<AuthResult<FireUser>> reload() async {
    final reloaded = await _withUser((user) => user.reload());
    return reloaded.flatMap(
      (_) => switch (currentUser) {
        final user? => FireSuccess(user),
        null => const FireFailure(_nobody),
      },
    );
  }

  /// Sends an email with a link to choose a new password.
  ///
  /// Succeeds as well when there is no account with this address, whatever the
  /// settings of the project. Show: "If there is an account with this address,
  /// we have sent a link to it." Needs the network.
  @useResult
  Future<AuthResult<void>> sendPasswordReset(String email) async {
    if (email.isEmpty) return const FireFailure(_noEmail);
    return _guard.run(
      () => _ignoring(
        'user-not-found',
        () => nativeAuth.sendPasswordResetEmail(email: email),
      ),
    );
  }

  /// Gives the signed-in user a new password, and ends the other sessions.
  ///
  /// Fails with [AuthErrorCode.requiresRecentLogin] when the last sign-in is
  /// too long ago, or with [AuthErrorCode.weakPassword]. Needs the network.
  @useResult
  Future<AuthResult<void>> changePassword(String newPassword) async {
    if (newPassword.isEmpty) return const FireFailure(_noNewPassword);
    return _withUser((user) => user.updatePassword(newPassword));
  }

  /// Sends a link to [newEmail]. The address of the signed-in user changes when
  /// the link is opened, and not before.
  ///
  /// Succeeds as well when the address belongs to another account; no email is
  /// sent then. Show: "Open the link that we have sent to the new address." The
  /// change ends every session, so the next call about the user can fail with
  /// [AuthErrorCode.unauthenticated].
  ///
  /// Fails with [AuthErrorCode.requiresRecentLogin] when the last sign-in is
  /// too long ago. Needs the network.
  @useResult
  Future<AuthResult<void>> requestEmailChange(String newEmail) async {
    if (newEmail.isEmpty) return const FireFailure(_noEmail);
    return _withUser(
      (user) => _ignoring(
        'email-already-in-use',
        () => user.verifyBeforeUpdateEmail(newEmail),
      ),
    );
  }

  /// Opens the window of [provider] and adds the account that the user chooses
  /// to the signed-in user, who can then sign in with either.
  ///
  /// A guest becomes a full user this way and keeps the id, so nothing that
  /// belongs to it is lost.
  ///
  /// Fails with [AuthErrorCode.credentialAlreadyInUse] when another user has
  /// this account, with [AuthErrorCode.accountExistsWithDifferentCredential]
  /// when another user has its address, or with
  /// [AuthErrorCode.providerAlreadyLinked]. Platforms, time limit and the other
  /// failures are those of [signInWithProvider].
  @experimental
  @useResult
  Future<AuthResult<FireUser>> linkWithProvider(FireProvider provider) => _link(
    (user) => askProvider(
      provider,
      popup: user.linkWithPopup,
      native: user.linkWithProvider,
    ),
    isProven: true,
    waitsForUser: true,
  );

  /// Adds the account of [credential] to the signed-in user, like
  /// [linkWithProvider]. Works on every platform.
  ///
  /// With [FireCredential.email], an address that is taken fails with
  /// [AuthErrorCode.invalidCredentials]: see [registerWithEmail]. Needs the
  /// network.
  @useResult
  Future<AuthResult<FireUser>> linkWithCredential(
    FireCredential credential,
  ) async {
    if (problemOf(credential) case final problem?) return FireFailure(problem);
    return _link(
      (user) => user.linkWithCredential(credential.nativeCredential),
      isProven: credential.nativeCredential is! EmailAuthCredential,
    );
  }

  /// Takes a way to sign in from the signed-in user, for example `google.com`.
  /// [FireUser.providerIds] has the ones there are.
  ///
  /// Without the last one the user cannot come back after signing out, so keep
  /// one. Fails with [AuthErrorCode.providerNotLinked]. Needs the network.
  @useResult
  Future<AuthResult<FireUser>> unlink(String providerId) =>
      _withUser((user) async => fireUserOf(await user.unlink(providerId)));

  /// Opens the window of [provider] to prove again who is signed in, which some
  /// calls ask for: see [AuthErrorCode.requiresRecentLogin].
  ///
  /// Fails with [AuthErrorCode.userMismatch] when the user chooses another
  /// account; the session stays as it was. Platforms, time limit and the other
  /// failures are those of [signInWithProvider].
  @experimental
  @useResult
  Future<AuthResult<void>> reauthenticateWithProvider(FireProvider provider) =>
      _reauthenticate(
        (user) => askProvider(
          provider,
          popup: user.reauthenticateWithPopup,
          native: user.reauthenticateWithProvider,
        ),
        isProven: true,
        waitsForUser: true,
      );

  /// Proves again who is signed in, like [reauthenticateWithProvider]. Works on
  /// every platform.
  ///
  /// Fails with [AuthErrorCode.invalidCredentials] for a wrong password, and
  /// for every other address, whether somebody has an account with it or not.
  /// Needs the network.
  ///
  /// Windows needs `firebase_auth` 6.7.0. Before it, the SDK never answers
  /// after a right password, and this fails with [AuthErrorCode.timeout].
  @useResult
  Future<AuthResult<void>> reauthenticateWithCredential(
    FireCredential credential,
  ) async {
    if (problemOf(credential) case final problem?) return FireFailure(problem);
    return _checkingPassword(
      credential,
      () => _reauthenticate(
        (user) =>
            user.reauthenticateWithCredential(credential.nativeCredential),
        isProven: credential.nativeCredential is! EmailAuthCredential,
      ),
    );
  }

  /// Deletes the account of the signed-in user for good, and ends the session.
  ///
  /// Only the account: documents and files of the user stay. To delete them as
  /// well, reauthenticate, delete them and call this last, because Security
  /// Rules do not know the user afterwards. An app with Sign in with Apple also
  /// has to revoke the token of Apple, with `revokeTokenWithAuthorizationCode`
  /// of [nativeAuth].
  ///
  /// Fails with [AuthErrorCode.requiresRecentLogin] when the last sign-in is
  /// too long ago. Needs the network.
  @useResult
  Future<AuthResult<void>> deleteAccount() =>
      _withUser((user) => user.delete());

  /// Ends the session on this device. Works offline.
  ///
  /// Succeeds when nobody is signed in. A guest cannot come back to the account
  /// afterwards.
  ///
  /// Does not stop a sign-in that is still on its way, such as one that has
  /// failed with [AuthErrorCode.timeout]. When it gets through after this, the
  /// user is signed in again, and [watchUser] says so.
  Future<AuthResult<void>> signOut() => _guard.run(nativeAuth.signOut);

  /// What the id token of the signed-in user says, custom claims included.
  ///
  /// The SDK keeps a token for up to an hour, so a claim that your server has
  /// just set is missing at first. [forceRefresh] asks for a new token. Use it
  /// after such a change and not for every call, because it needs the network.
  ///
  /// Fails with [AuthErrorCode.unauthenticated] when nobody is signed in or the
  /// session was ended elsewhere. Works offline while the kept token is valid,
  /// and fails with [AuthErrorCode.unavailable] after that.
  ///
  /// Two platforms need a later SDK than this package does:
  ///
  /// - Windows needs `firebase_auth` 7.2.0. Before it, the SDK does not pass on
  ///   the claims, and this fails with [AuthErrorCode.unsupportedPlatform].
  /// - Android needs 7.1.0 to say that the session was ended. Before it, that
  ///   is [AuthErrorCode.unknown], because the SDK loses the code.
  @useResult
  Future<AuthResult<AuthClaims>> getClaims({bool forceRefresh = false}) =>
      _withUser((user) async {
        final token = await user.getIdTokenResult(forceRefresh);
        // Every token has claims, such as `sub`. Without this, somebody with a
        // role would look like somebody without one.
        final claims =
            token.claims ??
            (throw UnsupportedError(
              'This version of firebase_auth does not pass on the claims here.',
            ));
        return AuthClaims(claims);
      });

  Future<AuthResult<FireUser>> _signIn(
    Future<UserCredential> Function() action,
  ) => _guard.run(() async => _userOf(await action()));

  /// Does for every project what email enumeration protection does: [code]
  /// would say whether an account exists, so it is a success.
  static Future<void> _ignoring(
    String code,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      if (error.code != code) rethrow;
    }
  }

  /// Runs [check] under the lock when [credential] has a password.
  Future<AuthResult<T>> _checkingPassword<T>(
    FireCredential credential,
    Future<AuthResult<T>> Function() check,
  ) => switch (credential.nativeCredential) {
    EmailAuthCredential(:final email, password: _?) => _lock.guard(
      email,
      check,
    ),
    _ => check(),
  };

  Future<AuthResult<FireUser>> _link(
    Future<UserCredential> Function(User user) action, {
    required bool isProven,
    bool waitsForUser = false,
  }) async {
    final result = await _withUser(
      (user) async => _userOf(await action(user)),
      waitsForUser: waitsForUser,
    );
    return _corrected(result, (it) => toLinkError(it, isProven: isProven));
  }

  Future<AuthResult<void>> _reauthenticate(
    Future<UserCredential> Function(User user) action, {
    required bool isProven,
    bool waitsForUser = false,
  }) async {
    final result = await _withUser<void>((user) async {
      await action(user);
    }, waitsForUser: waitsForUser);
    return _corrected(result, (it) => toReauthError(it, isProven: isProven));
  }

  static AuthResult<T> _corrected<T>(
    AuthResult<T> result,
    AuthError Function(AuthError error) correct,
  ) => switch (result) {
    FireSuccess() => result,
    FireFailure(:final error) => FireFailure(correct(error)),
  };

  /// Runs [action] with the signed-in user. Fails when there is none.
  Future<AuthResult<T>> _withUser<T>(
    Future<T> Function(User user) action, {
    bool waitsForUser = false,
  }) async {
    final user = nativeAuth.currentUser;
    if (user == null) return const FireFailure(_nobody);
    return waitsForUser
        ? _guard.runWithUser(() => action(user), isSignedIn: true)
        : _guard.run(() => action(user), isSignedIn: true);
  }

  static const _nobody = AuthError(
    AuthErrorCode.unauthenticated,
    message: 'Nobody is signed in.',
  );

  static const _noEmail = AuthError(
    AuthErrorCode.invalidEmail,
    message: 'The email is empty.',
  );

  static const _noPassword = AuthError(
    AuthErrorCode.invalidCredentials,
    message: 'The password is empty.',
  );

  static const _noNewPassword = AuthError(
    AuthErrorCode.weakPassword,
    message: 'The password is empty.',
  );

  static const _noPhoneNumber = AuthError(
    AuthErrorCode.invalidPhoneNumber,
    message: 'The phone number is empty.',
  );

  /// The SDK types the user as nullable for a redirect without a result, which
  /// this package does not use.
  static FireUser _userOf(UserCredential credential) =>
      _fireUserOrNull(credential.user) ??
      (throw StateError('The SDK signed in without a user.'));

  static FireUser? _fireUserOrNull(User? user) =>
      user == null ? null : fireUserOf(user);
}
