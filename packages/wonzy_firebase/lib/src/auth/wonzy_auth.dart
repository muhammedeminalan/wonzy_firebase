import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:wonzy_firebase/src/auth/auth_claims.dart';
import 'package:wonzy_firebase/src/auth/auth_config.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/auth/auth_guard.dart';
import 'package:wonzy_firebase/src/auth/fire_user.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';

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
  /// Throws an [ArgumentError] when [config] cannot work.
  WonzyAuth(this.nativeAuth, {AuthConfig config = const AuthConfig()})
    : _guard = AuthGuard(config) {
    checkAuthConfig(config);
  }

  /// The instance of the SDK, for what this package does not cover.
  ///
  /// Its calls throw a [FirebaseAuthException] instead of returning a failure.
  final FirebaseAuth nativeAuth;

  final AuthGuard _guard;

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
  /// an unknown address alike, with [AuthErrorCode.userDisabled] or with
  /// [AuthErrorCode.tooManyRequests]. Needs the network.
  Future<AuthResult<FireUser>> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (email.isEmpty) return const FireFailure(_noEmail);
    if (password.isEmpty) return const FireFailure(_noPassword);
    return _signIn(
      () => nativeAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      ),
    );
  }

  /// Ends the session on this device. Works offline.
  ///
  /// Succeeds when nobody is signed in. A guest cannot come back to the account
  /// afterwards.
  Future<AuthResult<void>> signOut() => _guard.run(nativeAuth.signOut);

  /// What the id token of the signed-in user says, custom claims included.
  ///
  /// The SDK keeps a token for up to an hour, so a claim that your server has
  /// just set is missing at first. [forceRefresh] asks for a new token. Use it
  /// after such a change and not for every call, because it needs the network.
  ///
  /// Fails with [AuthErrorCode.unauthenticated] when nobody is signed in or the
  /// session was ended elsewhere. Works offline while the kept token is valid,
  /// and fails with [AuthErrorCode.network] after that.
  Future<AuthResult<AuthClaims>> getClaims({bool forceRefresh = false}) =>
      _withUser((user) async {
        final token = await user.getIdTokenResult(forceRefresh);
        return AuthClaims(token.claims ?? const {});
      });

  Future<AuthResult<FireUser>> _signIn(
    Future<UserCredential> Function() action,
  ) => _guard.run(() async => _userOf(await action()));

  /// Runs [action] with the signed-in user. Fails when there is none.
  Future<AuthResult<T>> _withUser<T>(
    Future<T> Function(User user) action,
  ) async {
    final user = nativeAuth.currentUser;
    if (user == null) return const FireFailure(_nobody);
    return _guard.run(() => action(user), isSignedIn: true);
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

  /// The SDK types the user as nullable for a redirect without a result, which
  /// this package does not use.
  static FireUser _userOf(UserCredential credential) =>
      _fireUserOrNull(credential.user) ??
      (throw StateError('The SDK signed in without a user.'));

  static FireUser? _fireUserOrNull(User? user) =>
      user == null ? null : fireUserOf(user);
}
