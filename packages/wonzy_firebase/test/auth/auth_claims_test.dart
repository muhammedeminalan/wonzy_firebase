import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';

import '../support/auth_stubs.dart';

void main() {
  group('AuthClaims', () {
    final claims = AuthClaims(const {
      'admin': true,
      'guest': false,
      'role': 'editor',
      'level': 3,
      'clubs': ['chess'],
    });

    test('isTrue accepts nothing but true', () {
      expect(claims.isTrue('admin'), isTrue);
      expect(claims.isTrue('guest'), isFalse);
      expect(claims.isTrue('role'), isFalse);
      expect(claims.isTrue('missing'), isFalse);
      expect(AuthClaims(const {'admin': 'true'}).isTrue('admin'), isFalse);
    });

    test('value is typed', () {
      expect(claims.value<String>('role'), 'editor');
      expect(claims.value<num>('level'), 3);
      expect(claims.value<List<Object?>>('clubs'), ['chess']);
    });

    test('value reads claims in claims, also in a list', () {
      // What the message codec of Flutter and the web make of an object.
      final nested = AuthClaims(const {
        'firebase': <Object?, Object?>{
          'identities': <Object?, Object?>{'email': <Object?>[]},
        },
        'clubs': <Object?>[
          <Object?, Object?>{'id': 'chess'},
        ],
      });

      final firebase = nested.value<Map<String, Object?>>('firebase');
      final clubs = nested.value<List<Object?>>('clubs');

      expect(firebase?['identities'], isA<Map<String, Object?>>());
      expect(clubs?.single, isA<Map<String, Object?>>());
      expect(firebase?.clear, throwsUnsupportedError);
      expect(clubs?.clear, throwsUnsupportedError);
    });

    test('value is null for a missing claim and for another type', () {
      expect(claims.value<String>('missing'), isNull);
      expect(claims.value<String>('level'), isNull);
    });

    test('cannot be changed', () {
      final source = <String, Object?>{'admin': false};
      final copy = AuthClaims(source);
      source['admin'] = true;

      expect(copy.isTrue('admin'), isFalse);
      expect(() => copy.all['admin'] = true, throwsUnsupportedError);
    });

    test('toString does not leak personal data', () {
      expect(
        '${AuthClaims(const {'email': 'a@example.com', 'admin': true})}',
        'AuthClaims(email, admin)',
      );
    });
  });

  group('getClaims', () {
    final script = SdkScript();
    final user = StubUser(script: script, claims: {'admin': true});

    setUp(() {
      script
        ..calls.clear()
        ..error = null;
    });

    test('reads the kept token, or asks for a new one', () async {
      final auth = WonzyAuth(StubAuth(currentUser: user));

      final kept = await auth.getClaims();
      final fresh = await auth.getClaims(forceRefresh: true);

      expect(kept.dataOrNull?.isTrue('admin'), isTrue);
      expect(fresh.isSuccess, isTrue);
      expect(script.calls, ['getIdTokenResult false', 'getIdTokenResult true']);
    });

    test('fails when the SDK does not pass on the claims', () async {
      // Windows before firebase_auth 7.2.0.
      final auth = WonzyAuth(StubAuth(currentUser: StubUser()));

      final result = await auth.getClaims();

      expect(result.errorOrNull?.code, AuthErrorCode.unsupportedPlatform);
      expect(result.errorOrNull?.message, contains('claims'));
    });

    test('fails when nobody is signed in', () async {
      final result = await WonzyAuth(StubAuth()).getClaims();

      expect(result.errorOrNull?.code, AuthErrorCode.unauthenticated);
    });

    for (final (sdk, code) in const [
      ('user-token-expired', AuthErrorCode.unauthenticated),
      ('user-not-found', AuthErrorCode.unauthenticated),
      ('network-request-failed', AuthErrorCode.unavailable),
    ]) {
      test('fails with ${code.name} for $sdk', () async {
        script.error = FirebaseAuthException(code: sdk);

        final result = await WonzyAuth(StubAuth(currentUser: user)).getClaims();

        expect(result.errorOrNull?.code, code);
      });
    }
  });
}
