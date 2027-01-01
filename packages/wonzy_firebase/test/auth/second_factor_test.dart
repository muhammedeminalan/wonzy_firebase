import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/auth_error_mapper.dart';

import '../support/auth_stubs.dart';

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
const _unknown = MultiFactorInfo(
  enrollmentTimestamp: 3,
  factorId: 'passkey',
  uid: 'f3',
  displayName: null,
);

void main() {
  test('a challenge has the factors that have a type, in order', () {
    final resolver = StubResolver(hints: const [_phone, _unknown, _totp]);

    final challenge = SecondFactorChallenge(resolver);

    expect(challenge.nativeResolver, same(resolver));
    expect(challenge.factors, [
      isA<PhoneSecondFactor>()
          .having((it) => it.phoneNumber, 'phoneNumber', '+*******2233')
          .having((it) => it.displayName, 'displayName', 'Work phone')
          .having((it) => it.nativeFactor, 'nativeFactor', same(_phone)),
      isA<TotpSecondFactor>()
          .having((it) => it.displayName, 'displayName', null)
          .having((it) => it.nativeFactor, 'nativeFactor', same(_totp)),
    ]);
    expect(challenge.factors.clear, throwsUnsupportedError);
  });

  test('the error of a first step brings the challenge along', () {
    final resolver = StubResolver(hints: const [_totp]);

    final error = toAuthError(
      StubMultiFactorException(resolver),
      StackTrace.empty,
    );

    expect(error.code, AuthErrorCode.secondFactorRequired);
    expect(error.message, 'raw second-factor-required');
    expect(error.secondFactor?.nativeResolver, same(resolver));
  });

  test('the error has no challenge when the SDK does not pass it on', () {
    final error = toAuthError(
      FirebaseAuthException(code: 'multi-factor-auth-required'),
      StackTrace.empty,
    );

    expect(error.code, AuthErrorCode.secondFactorRequired);
    expect(error.secondFactor, isNull);
  });
}
