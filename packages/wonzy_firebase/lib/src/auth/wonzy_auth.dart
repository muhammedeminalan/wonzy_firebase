import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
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

  /// Ends the session on this device. Works offline.
  ///
  /// Succeeds when nobody is signed in. A guest cannot come back to the account
  /// afterwards.
  Future<AuthResult<void>> signOut() => _guard.run(nativeAuth.signOut);

  static FireUser? _fireUserOrNull(User? user) =>
      user == null ? null : fireUserOf(user);
}
