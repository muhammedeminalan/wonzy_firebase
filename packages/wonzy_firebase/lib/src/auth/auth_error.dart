import 'package:wonzy_firebase/src/auth/second_factor.dart';
import 'package:wonzy_firebase/src/core/fire_error.dart';
import 'package:wonzy_firebase/src/core/fire_result.dart';

/// The outcome of an Auth call.
typedef AuthResult<T> = FireResult<T, AuthError>;

/// Why an Auth call failed, and what to tell the user.
///
/// No code says whether an account exists, except to somebody who has proven
/// to own it.
enum AuthErrorCode {
  /// The account is not accepted as it was given.
  ///
  /// One code on purpose for a wrong password, an unknown address, an expired
  /// token and, when registering, an address that is taken. Telling them apart
  /// would let anybody find out who has an account. Show:
  ///
  /// - after signing in: "The email or the password is wrong."
  /// - after registering: "We could not create this account. If you already
  ///   have one, sign in or reset your password."
  invalidCredentials,

  /// The text is not an email address. Show it next to the field.
  invalidEmail,

  /// The new password does not meet the rules of the project. Show the rules;
  /// without any, Firebase asks for 6 characters.
  weakPassword,

  /// An administrator has disabled the account. Point to your support.
  userDisabled,

  /// Firebase blocks this device or number for a while, or the project has used
  /// up its quota for SMS. Ask the user to try again later.
  tooManyRequests,

  /// There were too many wrong passwords for this address on this device. Show
  /// how long to wait, which is [AuthError.retryAfter], and offer to reset the
  /// password.
  ///
  /// Only this package returns it, and only with `AuthConfig.throttle`.
  lockedOut,

  /// The server cannot be reached. Ask to check the connection.
  network,

  /// The server did not answer in time. Show the same as for [network].
  ///
  /// The call may still get through later. Only this package returns it.
  timeout,

  /// The last sign-in is too long ago for a sensitive change: a new password, a
  /// new address, or deleting the account.
  ///
  /// Let the user prove again who is there, and repeat the call:
  ///
  /// ```dart
  /// final result = await auth.deleteAccount();
  /// if (result.errorOrNull?.code == AuthErrorCode.requiresRecentLogin) {
  ///   // Ask for the password here. FireUser.providerIds says which ways the
  ///   // user has; for `google.com`, use reauthenticateWithProvider instead.
  ///   final proof = await auth.reauthenticateWithCredential(
  ///     FireCredential.email(email: email, password: password),
  ///   );
  ///   if (proof.isSuccess) await auth.deleteAccount();
  /// }
  /// ```
  requiresRecentLogin,

  /// Nobody is signed in, or the session has ended. Show the sign-in screen.
  unauthenticated,

  /// The user proved to own another account than the one that is signed in.
  userMismatch,

  /// The text is not a phone number in the international format, such as
  /// `+905551112233`. Show it next to the field.
  invalidPhoneNumber,

  /// The code from the SMS or the authenticator app is wrong or has expired.
  /// Let the user type it again or ask for a new one.
  ///
  /// Apple platforms have a single code for everything that goes wrong in the
  /// second step of a sign-in, such as being offline. It becomes this one.
  invalidVerificationCode,

  /// The user closed the window of the provider. Show nothing.
  cancelled,

  /// The browser blocked the window of the provider. Web only. Ask the user to
  /// allow pop-ups, and call from the handler of a tap.
  popupBlocked,

  /// The provider account or phone number belongs to another user already.
  /// Offer to sign in with it instead of linking it.
  ///
  /// Only somebody who has proven to own it gets this code.
  credentialAlreadyInUse,

  /// There is an account with the email address of this provider account, but
  /// with another way to sign in. Ask the user to sign in the other way, and
  /// link the provider afterwards.
  ///
  /// Only somebody who is signed in to the provider gets this code.
  accountExistsWithDifferentCredential,

  /// The user has linked an account of this provider already.
  providerAlreadyLinked,

  /// The user has not linked an account of this provider.
  providerNotLinked,

  /// The password was right, and the account wants a second proof. Go on with
  /// [AuthError.secondFactor]: [SecondFactorChallenge] shows how.
  secondFactorRequired,

  /// The project refuses this user: a blocking function said no, or signing up
  /// is closed. [AuthError.message] can hold the text of the function.
  blockedByProject,

  /// Something is missing in the Firebase console or in the setup of the app,
  /// for example a provider that is not enabled. [AuthError.message] says what.
  misconfigured,

  /// The platform has no such call. The methods say where they work.
  unsupportedPlatform,

  /// Any other error of the SDK. Look at [AuthError.cause].
  unknown,
}

/// A failed Auth call. Switch on [code].
final class AuthError implements FireError {
  /// Creates an error, for example to return a failure from a fake in a test.
  const AuthError(
    this.code, {
    this.message,
    this.cause,
    this.stackTrace,
    this.secondFactor,
    this.retryAfter,
  });

  /// What went wrong.
  final AuthErrorCode code;

  /// The raw text of the SDK. For logs only.
  ///
  /// Never show it: it is not translated, and it can say whether an account
  /// exists.
  @override
  final String? message;

  /// The original exception. For logs only, like [message].
  ///
  /// It can hold an email address and a token of the provider. Remove them
  /// before it leaves the device.
  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  /// What is needed to go on after [AuthErrorCode.secondFactorRequired].
  ///
  /// `null` for every other code, and after `reauthenticateWithProvider` on the
  /// web, where the SDK does not pass it on. Use another way to reauthenticate
  /// there.
  final SecondFactorChallenge? secondFactor;

  /// How long the address stays locked, after [AuthErrorCode.lockedOut].
  ///
  /// `null` for every other code: Firebase does not say how long its own
  /// [AuthErrorCode.tooManyRequests] lasts.
  final Duration? retryAfter;

  @override
  bool get isUnexpected => switch (code) {
    AuthErrorCode.misconfigured ||
    AuthErrorCode.unsupportedPlatform ||
    AuthErrorCode.unknown => true,
    AuthErrorCode.invalidCredentials ||
    AuthErrorCode.invalidEmail ||
    AuthErrorCode.weakPassword ||
    AuthErrorCode.userDisabled ||
    AuthErrorCode.tooManyRequests ||
    AuthErrorCode.lockedOut ||
    AuthErrorCode.network ||
    AuthErrorCode.timeout ||
    AuthErrorCode.requiresRecentLogin ||
    AuthErrorCode.unauthenticated ||
    AuthErrorCode.userMismatch ||
    AuthErrorCode.invalidPhoneNumber ||
    AuthErrorCode.invalidVerificationCode ||
    AuthErrorCode.cancelled ||
    AuthErrorCode.popupBlocked ||
    AuthErrorCode.credentialAlreadyInUse ||
    AuthErrorCode.accountExistsWithDifferentCredential ||
    AuthErrorCode.providerAlreadyLinked ||
    AuthErrorCode.providerNotLinked ||
    AuthErrorCode.secondFactorRequired ||
    AuthErrorCode.blockedByProject => false,
  };

  @override
  String toString() {
    final parts = [code.name, if (message != null) 'message: $message'];
    return 'AuthError(${parts.join(', ')})';
  }
}
