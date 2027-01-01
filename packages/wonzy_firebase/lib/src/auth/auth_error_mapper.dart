import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/auth/second_factor.dart';

/// Turns anything that an Auth call threw into an [AuthError].
///
/// With [isSignedIn], an unknown user is the one of the session: the account
/// was deleted in the meantime.
AuthError toAuthError(
  Object error,
  StackTrace stackTrace, {
  bool isSignedIn = false,
}) => switch (error) {
  AuthError() => error,
  TimeoutException(:final message) => AuthError(
    AuthErrorCode.timeout,
    message: message,
    cause: error,
    stackTrace: stackTrace,
  ),
  FirebaseException(:final code, :final message) => AuthError(
    isSignedIn && code == 'user-not-found'
        ? AuthErrorCode.unauthenticated
        : authErrorCodeOf(code),
    message: message,
    cause: error,
    stackTrace: stackTrace,
    secondFactor: switch (error) {
      FirebaseAuthMultiFactorException(:final resolver) =>
        SecondFactorChallenge(resolver),
      _ => null,
    },
  ),
  // Covers UnimplementedError, which the SDK throws for a missing platform.
  UnsupportedError(:final message) => AuthError(
    AuthErrorCode.unsupportedPlatform,
    message: message,
    cause: error,
    stackTrace: stackTrace,
  ),
  _ => AuthError(
    AuthErrorCode.unknown,
    message: '$error',
    cause: error,
    stackTrace: stackTrace,
  ),
};

/// Corrects what a failure to link an account says about other accounts.
///
/// With [isProven], the user has just shown to own the new account, so they may
/// hear that it is in use. An address that was only typed can be anybody's.
AuthError toLinkError(AuthError error, {required bool isProven}) =>
    switch (error.cause) {
      FirebaseException(code: 'email-already-in-use') when isProven =>
        _withCode(error, AuthErrorCode.accountExistsWithDifferentCredential),
      FirebaseException(code: 'credential-already-in-use') when !isProven =>
        _withCode(error, AuthErrorCode.invalidCredentials),
      _ => error,
    };

/// Corrects what a failure to reauthenticate says about other accounts.
///
/// 'user-not-found' is about the credential here, and not about the session.
/// The web SDK turns it into 'user-mismatch', which the other platforms only
/// use for an account that exists.
///
/// With [isProven], the user has just shown to own the other account, so they
/// may hear that it is the wrong one. An address that was only typed can be
/// anybody's: it must look like a wrong password.
AuthError toReauthError(AuthError error, {required bool isProven}) =>
    switch (error.cause) {
      FirebaseException(code: 'user-not-found' || 'user-mismatch') => _withCode(
        error,
        isProven
            ? AuthErrorCode.userMismatch
            : AuthErrorCode.invalidCredentials,
      ),
      _ => error,
    };

AuthError _withCode(AuthError error, AuthErrorCode code) => AuthError(
  code,
  message: error.message,
  cause: error.cause,
  stackTrace: error.stackTrace,
);

/// Translates `FirebaseAuthException.code`.
///
/// The list is https://firebase.google.com/docs/auth/flutter/errors. Never
/// returns a code that only this package uses.
AuthErrorCode authErrorCodeOf(String code) => switch (code) {
  // With email enumeration protection, a failed sign-in is the first or the
  // second one. Without it, the SDK says what was wrong: nobody may see that.
  'invalid-credential' ||
  'invalid-login-credentials' ||
  'INVALID_LOGIN_CREDENTIALS' ||
  'wrong-password' ||
  'invalid-password' ||
  'missing-password' ||
  'rejected-credential' ||
  'user-not-found' ||
  'email-already-in-use' => AuthErrorCode.invalidCredentials,
  'invalid-email' ||
  'missing-email' ||
  'invalid-recipient-email' => AuthErrorCode.invalidEmail,
  'weak-password' ||
  'password-does-not-meet-requirements' => AuthErrorCode.weakPassword,
  'user-disabled' => AuthErrorCode.userDisabled,
  'too-many-requests' || 'quota-exceeded' => AuthErrorCode.tooManyRequests,
  // 'timeout' is the one of the browser. AuthErrorCode.timeout is our own.
  'network-request-failed' ||
  'web-network-request-failed' ||
  'timeout' => AuthErrorCode.unavailable,
  'requires-recent-login' => AuthErrorCode.requiresRecentLogin,
  'no-current-user' ||
  'no-signed-in-user' ||
  'null-user' ||
  'user-signed-out' ||
  'user-token-expired' ||
  'invalid-user-token' => AuthErrorCode.unauthenticated,
  'user-mismatch' => AuthErrorCode.userMismatch,
  'invalid-phone-number' ||
  'missing-phone-number' => AuthErrorCode.invalidPhoneNumber,
  'invalid-verification-code' ||
  'missing-verification-code' ||
  'missing-code' ||
  'invalid-verification-id' ||
  'missing-verification-id' ||
  'session-expired' ||
  'code-expired' ||
  'invalid-multi-factor-session' ||
  'resolve-signin-failed' => AuthErrorCode.invalidVerificationCode,
  'canceled' ||
  'cancelled' ||
  'user-cancelled' ||
  'popup-closed-by-user' ||
  'cancelled-popup-request' ||
  'redirect-cancelled-by-user' ||
  'web-context-canceled' ||
  'web-context-cancelled' => AuthErrorCode.cancelled,
  'popup-blocked' => AuthErrorCode.popupBlocked,
  'credential-already-in-use' => AuthErrorCode.credentialAlreadyInUse,
  'account-exists-with-different-credential' ||
  // Windows.
  'account-exists-with-different-credentials' =>
    AuthErrorCode.accountExistsWithDifferentCredential,
  'provider-already-linked' => AuthErrorCode.providerAlreadyLinked,
  'no-such-provider' => AuthErrorCode.providerNotLinked,
  'second-factor-required' ||
  'multi-factor-auth-required' => AuthErrorCode.secondFactorRequired,
  'blocking-function-error-response' ||
  'blocking-cloud-function-returned-error' ||
  'login-blocked' ||
  'admin-restricted-operation' => AuthErrorCode.blockedByProject,
  'unsupported-platform' ||
  'unsupported-platform-operation' ||
  'operation-not-supported-in-this-environment' ||
  'web-storage-unsupported' ||
  'api-not-available' ||
  'unimplemented' => AuthErrorCode.unsupportedPlatform,
  _ when _setupCodes.contains(code) => AuthErrorCode.misconfigured,
  _ => AuthErrorCode.unknown,
};

/// Only a developer can fix these, in the console or in the app.
const _setupCodes = {
  'operation-not-allowed',
  'app-not-authorized',
  'invalid-api-key',
  'invalid-app-id',
  'invalid-cert-hash',
  'invalid-client-id',
  'invalid-oauth-client-id',
  'invalid-oauth-provider',
  'invalid-provider-id',
  'auth-domain-config-required',
  'unauthorized-domain',
  'unsupported-first-factor',
  // The templates and the links of emails.
  'invalid-message-payload',
  'invalid-sender',
  'invalid-continue-uri',
  'missing-continue-uri',
  'unauthorized-continue-uri',
  'missing-android-pkg-name',
  'missing-ios-bundle-id',
  'invalid-dynamic-link-domain',
  'invalid-hosting-link-domain',
  'dynamic-link-not-activated',
  // The proof that an SMS is asked for by the real app.
  'app-not-verified',
  'app-verification-failed',
  'captcha-check-failed',
  'invalid-app-credential',
  'missing-app-credential',
  'missing-app-token',
  'missing-client-identifier',
  'notification-not-forwarded',
  'recaptcha-not-enabled',
  'recaptcha-sdk-not-linked',
  'recaptcha-site-key-missing',
};
