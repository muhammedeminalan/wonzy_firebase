import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the stubs answer, and what they were asked.
class SdkScript {
  /// One line for every call, in order.
  final calls = <String>[];

  /// Thrown by every call while it is set.
  Object? error;

  /// Whether the server never answers.
  bool hangs = false;

  /// The server answers when this completes, and at once while it is `null`.
  Future<void>? delay;

  Future<T> answer<T>(String call, T Function() value) async {
    calls.add(call);
    if (hangs) return Completer<T>().future;
    if (delay case final delay?) await delay;
    if (error case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
    return value();
  }
}

/// The SDK. Whatever is not overridden throws.
class StubAuth extends Fake implements FirebaseAuth {
  StubAuth({this.currentUser, SdkScript? script})
    : script = script ?? SdkScript();

  final SdkScript script;

  /// The events of [userChanges] after the first one.
  final changes = StreamController<User?>.broadcast(sync: true);

  @override
  User? currentUser;

  /// Like the SDK: a stream that starts with the current user, and that is done
  /// when it is listened to again after a cancel.
  @override
  Stream<User?> userChanges() {
    Stream<User?> events() async* {
      yield currentUser;
      yield* changes.stream;
    }

    return events().asBroadcastStream(onCancel: (sub) => sub.cancel());
  }

  /// Who the next sign-in returns.
  User? nextUser = StubUser();

  Future<UserCredential> _signIn(String call) =>
      script.answer(call, () => StubUserCredential(currentUser = nextUser));

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => _signIn('createUser $email $password');

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _signIn('signInWithEmail $email $password');

  @override
  Future<UserCredential> signInAnonymously() => _signIn('signInAnonymously');

  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) =>
      _signIn('signInWithProvider ${provider.providerId}');

  @override
  Future<UserCredential> signInWithPopup(AuthProvider provider) =>
      _signIn('signInWithPopup ${provider.providerId}');

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) =>
      _signIn('signInWithCredential ${credential.providerId}');

  /// The callbacks of the last [verifyPhoneNumber], for the test to call.
  late PhoneVerificationCompleted verificationCompleted;
  late PhoneVerificationFailed verificationFailed;
  late PhoneCodeSent codeSent;
  late PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout;

  /// The second factor that the last [verifyPhoneNumber] was for.
  MultiFactorInfo? multiFactorInfo;
  MultiFactorSession? multiFactorSession;

  /// Called before [verifyPhoneNumber] returns, as the web does.
  void Function()? onVerifyPhoneNumber;

  @override
  Future<void> verifyPhoneNumber({
    required PhoneVerificationCompleted verificationCompleted,
    required PhoneVerificationFailed verificationFailed,
    required PhoneCodeSent codeSent,
    required PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? phoneNumber,
    PhoneMultiFactorInfo? multiFactorInfo,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    MultiFactorSession? multiFactorSession,
  }) {
    this.verificationCompleted = verificationCompleted;
    this.verificationFailed = verificationFailed;
    this.codeSent = codeSent;
    this.codeAutoRetrievalTimeout = codeAutoRetrievalTimeout;
    this.multiFactorInfo = multiFactorInfo;
    this.multiFactorSession = multiFactorSession;
    return script.answer(
      'verifyPhoneNumber $phoneNumber $forceResendingToken',
      () => onVerifyPhoneNumber?.call(),
    );
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) => script.answer('sendPasswordResetEmail $email', () {});

  @override
  Future<void> signOut() => script.answer('signOut', () => currentUser = null);
}

/// A user of the SDK. Whatever is not overridden throws.
class StubUser extends Fake implements User {
  StubUser({
    SdkScript? script,
    this.claims,
    this.uid = 'u1',
    this.email,
    this.emailVerified = false,
    this.isAnonymous = false,
    this.displayName,
    this.photoURL,
    this.phoneNumber,
    List<String> providers = const [],
  }) : script = script ?? SdkScript(),
       providerData = [for (final id in providers) StubUserInfo(id)];

  final SdkScript script;

  /// What the token of this user says.
  final Map<String, Object?>? claims;

  /// The SDK replaces its current user while it reloads.
  void Function()? onReload;

  @override
  final String uid;

  @override
  final String? email;

  @override
  final bool emailVerified;

  @override
  final bool isAnonymous;

  @override
  final String? displayName;

  @override
  final String? photoURL;

  @override
  final String? phoneNumber;

  @override
  final List<UserInfo> providerData;

  @override
  Future<void> reload() => script.answer('reload', () => onReload?.call());

  @override
  Future<void> sendEmailVerification([
    ActionCodeSettings? actionCodeSettings,
  ]) => script.answer('sendEmailVerification', () {});

  @override
  Future<void> updatePassword(String newPassword) =>
      script.answer('updatePassword $newPassword', () {});

  @override
  Future<void> verifyBeforeUpdateEmail(
    String newEmail, [
    ActionCodeSettings? actionCodeSettings,
  ]) => script.answer('verifyBeforeUpdateEmail $newEmail', () {});

  Future<UserCredential> _prove(String call) =>
      script.answer(call, () => StubUserCredential(nextUser ?? this));

  /// Who this user is after the next call that changes it.
  User? nextUser;

  @override
  Future<UserCredential> linkWithProvider(AuthProvider provider) =>
      _prove('linkWithProvider ${provider.providerId}');

  @override
  Future<UserCredential> linkWithPopup(AuthProvider provider) =>
      _prove('linkWithPopup ${provider.providerId}');

  @override
  Future<UserCredential> linkWithCredential(AuthCredential credential) =>
      _prove('linkWithCredential ${credential.providerId}');

  @override
  Future<UserCredential> reauthenticateWithProvider(AuthProvider provider) =>
      _prove('reauthenticateWithProvider ${provider.providerId}');

  @override
  Future<UserCredential> reauthenticateWithPopup(AuthProvider provider) =>
      _prove('reauthenticateWithPopup ${provider.providerId}');

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) => _prove('reauthenticateWithCredential ${credential.providerId}');

  @override
  Future<User> unlink(String providerId) =>
      script.answer('unlink $providerId', () => nextUser ?? this);

  @override
  Future<void> delete() => script.answer('delete', () {});

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) =>
      script.answer(
        'getIdTokenResult $forceRefresh',
        () => StubIdTokenResult(claims),
      );
}

class StubUserCredential extends Fake implements UserCredential {
  StubUserCredential(this.user);

  @override
  final User? user;
}

class StubIdTokenResult extends Fake implements IdTokenResult {
  StubIdTokenResult(this.claims);

  @override
  final Map<String, dynamic>? claims;
}

/// One way in which a [StubUser] can sign in.
class StubUserInfo extends Fake implements UserInfo {
  StubUserInfo(this.providerId);

  @override
  final String providerId;
}

/// What the SDK throws when the password was right.
class StubMultiFactorException extends Fake
    implements FirebaseAuthMultiFactorException {
  StubMultiFactorException(this.resolver);

  @override
  final MultiFactorResolver resolver;

  @override
  String get code => 'second-factor-required';

  @override
  String? get message => 'raw $code';
}

/// The second step of a sign-in.
class StubResolver extends Fake implements MultiFactorResolver {
  StubResolver({this.hints = const [], SdkScript? script})
    : script = script ?? SdkScript();

  final SdkScript script;

  /// What [resolveSignIn] was given.
  MultiFactorAssertion? assertion;

  @override
  final List<MultiFactorInfo> hints;

  @override
  final session = MultiFactorSession('s1');

  @override
  Future<UserCredential> resolveSignIn(MultiFactorAssertion assertion) {
    this.assertion = assertion;
    return script.answer('resolveSignIn', () => StubUserCredential(StubUser()));
  }
}
