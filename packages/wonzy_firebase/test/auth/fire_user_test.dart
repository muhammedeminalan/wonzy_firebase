import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/fire_user.dart' show fireUserOf;

import '../support/auth_stubs.dart';

void main() {
  const full = FireUser(
    uid: 'u1',
    email: 'a@example.com',
    isEmailVerified: true,
    isAnonymous: true,
    displayName: 'Ada',
    photoUrl: 'https://example.com/a.png',
    phoneNumber: '+905551112233',
    providerIds: {'password', 'google.com'},
  );

  test('copies every field of the SDK', () {
    final native = StubUser(
      email: 'a@example.com',
      emailVerified: true,
      isAnonymous: true,
      displayName: 'Ada',
      photoURL: 'https://example.com/a.png',
      phoneNumber: '+905551112233',
      providers: ['google.com', 'password'],
    );

    final user = fireUserOf(native);

    expect(user, full);
    expect(user.nativeUser, same(native));
  });

  test('has no field that the SDK does not know', () {
    expect(fireUserOf(StubUser()), const FireUser(uid: 'u1'));
  });

  test('turns the empty texts of Windows into null', () {
    final native = StubUser(
      email: '',
      displayName: '',
      photoURL: '',
      phoneNumber: '',
    );

    expect(fireUserOf(native), const FireUser(uid: 'u1'));
  });

  test('the providers cannot be changed', () {
    final user = fireUserOf(StubUser(providers: ['password']));

    expect(() => user.providerIds.add('google.com'), throwsUnsupportedError);
  });

  test('is equal when every field is, whatever the SDK user', () {
    final copy = FireUser(
      uid: full.uid,
      email: full.email,
      isEmailVerified: full.isEmailVerified,
      isAnonymous: full.isAnonymous,
      displayName: full.displayName,
      photoUrl: full.photoUrl,
      phoneNumber: full.phoneNumber,
      providerIds: const {'google.com', 'password'},
      nativeUser: StubUser(),
    );

    expect(copy, full);
    expect(copy.hashCode, full.hashCode);
  });

  test('differs when one field does', () {
    const base = FireUser(uid: 'u1');
    const others = [
      FireUser(uid: 'u2'),
      FireUser(uid: 'u1', email: 'a@example.com'),
      FireUser(uid: 'u1', isEmailVerified: true),
      FireUser(uid: 'u1', isAnonymous: true),
      FireUser(uid: 'u1', displayName: 'Ada'),
      FireUser(uid: 'u1', photoUrl: 'https://example.com/a.png'),
      FireUser(uid: 'u1', phoneNumber: '+905551112233'),
      FireUser(uid: 'u1', providerIds: {'password'}),
    ];

    for (final other in others) {
      expect(other, isNot(base));
    }
  });

  test('toString does not leak personal data', () {
    expect('$full', 'FireUser(u1)');
  });
}
