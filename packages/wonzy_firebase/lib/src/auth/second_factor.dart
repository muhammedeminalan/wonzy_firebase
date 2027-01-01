import 'package:firebase_auth/firebase_auth.dart';

/// The second step of a sign-in: the password was right, and the account wants
/// another proof.
///
/// A failure brings it along, as `AuthError.secondFactor`:
///
/// ```dart
/// final first = await auth.signInWithEmail(email: email, password: password);
/// final challenge = first.errorOrNull?.secondFactor;
/// if (challenge == null) return first;
/// // With more than one factor, let the user choose.
/// switch (challenge.factors.first) {
///   case final PhoneSecondFactor factor:
///     switch (await auth.sendSecondFactorCode(challenge, factor: factor)) {
///       case FireSuccess(data: final verification):
///         return auth.confirmSecondFactorSms(
///           challenge,
///           verification: verification,
///           smsCode: await askForCode(), // A screen of your app.
///         );
///       case FireFailure(:final error):
///         return FireFailure(error);
///     }
///   case final TotpSecondFactor factor:
///     return auth.confirmSecondFactorTotp(
///       challenge,
///       factor: factor,
///       code: await askForCode(), // From the authenticator app.
///     );
/// }
/// ```
///
/// Multi-factor authentication needs the upgrade of the project to Firebase
/// Authentication with Identity Platform, which has its own prices and limits:
/// https://firebase.google.com/docs/auth/flutter/multi-factor. It does not work
/// on Windows, and not after signing in as a guest or with a phone number.
///
/// This package covers the sign-in. To add a second factor to an account, use
/// `multiFactor` of `FireUser.nativeUser`.
final class SecondFactorChallenge {
  /// Wraps the [nativeResolver] of the SDK.
  SecondFactorChallenge(this.nativeResolver)
    : factors = List.unmodifiable(
        [
          for (final hint in nativeResolver.hints)
            switch (hint) {
              PhoneMultiFactorInfo() => PhoneSecondFactor(hint),
              TotpMultiFactorInfo() => TotpSecondFactor(hint),
              _ => null,
            },
        ].nonNulls,
      );

  /// The resolver of the SDK.
  final MultiFactorResolver nativeResolver;

  /// What the user can choose from.
  ///
  /// Empty when the account only has kinds that the SDK does not know by type:
  /// see the hints of [nativeResolver].
  final List<SecondFactor> factors;
}

/// One way to give the second proof.
///
/// A minor version can add ways, so end a `switch` with `_`.
sealed class SecondFactor {
  const SecondFactor._();

  /// The factor of the SDK.
  MultiFactorInfo get nativeFactor;

  /// The name that it got when the user added it, for example "Work phone".
  String? get displayName => nativeFactor.displayName;
}

/// A code in an SMS.
final class PhoneSecondFactor extends SecondFactor {
  /// Wraps the [nativeFactor] of the SDK.
  const PhoneSecondFactor(this.nativeFactor) : super._();

  @override
  final PhoneMultiFactorInfo nativeFactor;

  /// The number, for the user to recognize. Firebase hides a part of it.
  String get phoneNumber => nativeFactor.phoneNumber;
}

/// A code from an authenticator app.
final class TotpSecondFactor extends SecondFactor {
  /// Wraps the [nativeFactor] of the SDK.
  const TotpSecondFactor(this.nativeFactor) : super._();

  @override
  final TotpMultiFactorInfo nativeFactor;
}
