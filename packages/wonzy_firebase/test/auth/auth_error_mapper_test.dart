import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/auth/auth_error.dart';
import 'package:wonzy_firebase/src/auth/auth_error_mapper.dart';

void main() {
  // Every code of docs/auth/errors.md in firebase/flutterfire (the page
  // https://firebase.google.com/docs/auth/flutter/errors) and of
  // packages/auth/src/core/errors.ts in firebase/firebase-js-sdk.
  const sdkCodes = {
    AuthErrorCode.invalidCredentials: [
      'email-already-in-use',
      'invalid-credential',
      'invalid-login-credentials',
      'INVALID_LOGIN_CREDENTIALS',
      'invalid-password',
      'missing-password',
      'rejected-credential',
      'user-not-found',
      'wrong-password',
    ],
    AuthErrorCode.invalidEmail: [
      'invalid-email',
      'invalid-recipient-email',
      'missing-email',
    ],
    AuthErrorCode.weakPassword: [
      'password-does-not-meet-requirements',
      'weak-password',
    ],
    AuthErrorCode.userDisabled: ['user-disabled'],
    AuthErrorCode.tooManyRequests: ['quota-exceeded', 'too-many-requests'],
    AuthErrorCode.unavailable: [
      'network-request-failed',
      'timeout',
      'web-network-request-failed',
    ],
    AuthErrorCode.requiresRecentLogin: ['requires-recent-login'],
    AuthErrorCode.unauthenticated: [
      'invalid-user-token',
      'no-current-user',
      'no-signed-in-user',
      'null-user',
      'user-signed-out',
      'user-token-expired',
    ],
    AuthErrorCode.userMismatch: ['user-mismatch'],
    AuthErrorCode.invalidPhoneNumber: [
      'invalid-phone-number',
      'missing-phone-number',
    ],
    AuthErrorCode.invalidVerificationCode: [
      'code-expired',
      'invalid-multi-factor-session',
      'invalid-verification-code',
      'invalid-verification-id',
      'missing-code',
      'missing-verification-code',
      'missing-verification-id',
      'resolve-signin-failed',
      'session-expired',
    ],
    AuthErrorCode.cancelled: [
      'canceled',
      'cancelled',
      'cancelled-popup-request',
      'popup-closed-by-user',
      'redirect-cancelled-by-user',
      'user-cancelled',
      'web-context-canceled',
      'web-context-cancelled',
    ],
    AuthErrorCode.popupBlocked: ['popup-blocked'],
    AuthErrorCode.credentialAlreadyInUse: ['credential-already-in-use'],
    AuthErrorCode.accountExistsWithDifferentCredential: [
      'account-exists-with-different-credential',
      'account-exists-with-different-credentials',
    ],
    AuthErrorCode.providerAlreadyLinked: ['provider-already-linked'],
    AuthErrorCode.providerNotLinked: ['no-such-provider'],
    AuthErrorCode.secondFactorRequired: [
      'multi-factor-auth-required',
      'second-factor-required',
    ],
    AuthErrorCode.blockedByProject: [
      'admin-restricted-operation',
      'blocking-cloud-function-returned-error',
      'blocking-function-error-response',
      'login-blocked',
    ],
    AuthErrorCode.unsupportedPlatform: [
      'api-not-available',
      'operation-not-supported-in-this-environment',
      'unimplemented',
      'unsupported-platform',
      'unsupported-platform-operation',
      'web-storage-unsupported',
    ],
    AuthErrorCode.misconfigured: [
      'app-not-authorized',
      'app-not-verified',
      'app-verification-failed',
      'auth-domain-config-required',
      'captcha-check-failed',
      'dynamic-link-not-activated',
      'invalid-api-key',
      'invalid-app-credential',
      'invalid-app-id',
      'invalid-cert-hash',
      'invalid-client-id',
      'invalid-continue-uri',
      'invalid-dynamic-link-domain',
      'invalid-hosting-link-domain',
      'invalid-message-payload',
      'invalid-oauth-client-id',
      'invalid-oauth-provider',
      'invalid-provider-id',
      'invalid-sender',
      'missing-android-pkg-name',
      'missing-app-credential',
      'missing-app-token',
      'missing-client-identifier',
      'missing-continue-uri',
      'missing-ios-bundle-id',
      'notification-not-forwarded',
      'operation-not-allowed',
      'recaptcha-not-enabled',
      'recaptcha-sdk-not-linked',
      'recaptcha-site-key-missing',
      'unauthorized-continue-uri',
      'unauthorized-domain',
      'unsupported-first-factor',
    ],
    // Bugs, calls that this package does not make, and codes that hide what
    // went wrong: iOS says 'sign-in-failed' for almost everything after the
    // window of a provider has closed.
    AuthErrorCode.unknown: [
      'already-initialized',
      'alternate-client-identifier-required',
      'app-deleted',
      'app-not-installed',
      'argument-error',
      'cordova-not-ready',
      'cors-unsupported',
      'custom-token-mismatch',
      'dependent-sdk-initialized-before-auth',
      'email-change-needs-verification',
      'emulator-config-failed',
      'enroll-failed',
      'expired-action-code',
      'failed',
      'game-kit-not-linked',
      'generate-secret-failed',
      'internal-error',
      'invalid-action-code',
      'invalid-auth-event',
      'invalid-cordova-configuration',
      'invalid-custom-token',
      'invalid-emulator-scheme',
      'invalid-persistence-type',
      'invalid-recaptcha-action',
      'invalid-recaptcha-token',
      'invalid-recaptcha-version',
      'invalid-req-type',
      'invalid-response',
      'invalid-tenant-id',
      'keychain-error',
      'local-player-not-authenticated',
      'malformed-jwt',
      'maximum-second-factor-count-exceeded',
      'missing-activity',
      'missing-client-type',
      'missing-iframe-start',
      'missing-multi-factor-info',
      'missing-multi-factor-session',
      'missing-or-invalid-nonce',
      'missing-recaptcha-token',
      'missing-recaptcha-version',
      'multi-factor-info-not-found',
      'no-auth-event',
      'not-handled',
      'provider-link-failure',
      'recaptcha-action-creation-failed',
      'redirect-operation-pending',
      'retry-phone-auth',
      'second-factor-already-enrolled',
      'second-factor-already-in-use',
      'sign-in-failed',
      'sign-in-failure',
      'tenant-id-mismatch',
      'unenroll-failed',
      'unknown',
      'unknown-error',
      'unsupported-passthrough-operation',
      'unsupported-password-policy-schema-version',
      'unsupported-persistence-type',
      'unsupported-tenant-operation',
      'unverified-email',
      'web-context-already-presented',
      'web-internal-error',
      'web-user-interaction-failure',
      // What a later SDK could add.
      'brand-new',
      '',
    ],
  };
  const packageOnly = {AuthErrorCode.timeout, AuthErrorCode.lockedOut};
  final stack = StackTrace.fromString('the original stack');

  for (final MapEntry(key: code, value: codes) in sdkCodes.entries) {
    for (final sdk in codes) {
      test('$sdk becomes ${code.name} and keeps the original', () {
        final exception = FirebaseAuthException(code: sdk, message: 'raw text');

        final error = toAuthError(exception, stack);

        expect(error.code, code);
        expect(error.message, 'raw text');
        expect(error.cause, same(exception));
        expect(error.stackTrace, same(stack));
      });
    }
  }

  test('codes of this package never come out of the SDK mapping', () {
    final mapped = sdkCodes.keys.toSet();

    expect(mapped.intersection(packageOnly), isEmpty);
    expect(
      {...mapped, ...packageOnly},
      AuthErrorCode.values.toSet(),
      reason: 'every code is reachable',
    );
  });

  test('an unknown user ends the session, but is hidden at sign-in', () {
    final exception = FirebaseAuthException(code: 'user-not-found');

    expect(
      toAuthError(exception, stack, isSignedIn: true).code,
      AuthErrorCode.unauthenticated,
    );
    expect(
      toAuthError(exception, stack).code,
      AuthErrorCode.invalidCredentials,
    );
  });

  for (final (original, code, message) in <(Object, AuthErrorCode, String)>[
    (TimeoutException('too slow'), AuthErrorCode.timeout, 'too slow'),
    (
      UnimplementedError('not on macOS'),
      AuthErrorCode.unsupportedPlatform,
      'not on macOS',
    ),
    (
      PlatformException(code: 'channel-error'),
      AuthErrorCode.unknown,
      'channel-error',
    ),
  ]) {
    test('${original.runtimeType} becomes ${code.name}', () {
      final error = toAuthError(original, stack);

      expect(error.code, code);
      expect(error.message, contains(message));
      expect(error.cause, same(original));
      expect(error.stackTrace, same(stack));
    });
  }

  test('a corrected error keeps the original', () {
    AuthError sdk(String code) =>
        toAuthError(FirebaseAuthException(code: code, message: 'raw'), stack);
    final link = sdk('email-already-in-use');
    final proof = sdk('user-not-found');

    for (final (corrected, original, code) in [
      (
        toLinkError(link, isProven: true),
        link,
        AuthErrorCode.accountExistsWithDifferentCredential,
      ),
      (toReauthError(proof, isProven: true), proof, AuthErrorCode.userMismatch),
    ]) {
      expect(corrected.code, code);
      expect(corrected.message, 'raw');
      expect(corrected.cause, same(original.cause));
      expect(corrected.stackTrace, same(stack));
    }
  });

  test('an AuthError stays as it is', () {
    const original = AuthError(AuthErrorCode.unavailable);

    expect(toAuthError(original, stack), same(original));
  });
}
