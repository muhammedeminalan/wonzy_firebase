/// Firebase Authentication with typed results.
///
/// Not part of `wonzy_firebase.dart`, because not every app needs it.
library;

export 'core.dart';
export 'src/auth/auth_claims.dart' show AuthClaims;
export 'src/auth/auth_config.dart' show AuthConfig;
export 'src/auth/auth_error.dart' show AuthError, AuthErrorCode, AuthResult;
export 'src/auth/fire_credential.dart' show FireCredential;
export 'src/auth/fire_provider.dart' show FireProvider;
export 'src/auth/fire_user.dart' show FireUser;
export 'src/auth/phone_verification.dart' show PhoneVerification;
export 'src/auth/second_factor.dart'
    show
        PhoneSecondFactor,
        SecondFactor,
        SecondFactorChallenge,
        TotpSecondFactor;
export 'src/auth/sign_in_throttle.dart' show SignInThrottle;
export 'src/auth/wonzy_auth.dart' show WonzyAuth;
