import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

void main() {
  group('isUnexpected', () {
    const unexpected = {
      AuthErrorCode.misconfigured,
      AuthErrorCode.unsupportedPlatform,
      AuthErrorCode.unknown,
    };

    for (final code in AuthErrorCode.values) {
      test('is ${unexpected.contains(code)} for ${code.name}', () {
        expect(AuthError(code).isUnexpected, unexpected.contains(code));
      });
    }
  });

  test('toString shows what is known', () {
    const short = AuthError(AuthErrorCode.unavailable);
    const long = AuthError(AuthErrorCode.unknown, message: 'odd');

    expect('$short', 'AuthError(unavailable)');
    expect('$long', 'AuthError(unknown, message: odd)');
  });
}
