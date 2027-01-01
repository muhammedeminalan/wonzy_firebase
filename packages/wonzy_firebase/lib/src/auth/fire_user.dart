import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:meta/meta.dart';

/// Somebody who is signed in, as this device knew them at the time.
///
/// A snapshot: it does not change when the account does.
@immutable
final class FireUser {
  /// Creates a user, for example to return it from a fake in a test.
  const FireUser({
    required this.uid,
    this.email,
    this.isEmailVerified = false,
    this.isAnonymous = false,
    this.displayName,
    this.photoUrl,
    this.phoneNumber,
    this.providerIds = const {},
    this.nativeUser,
  });

  /// The id of the account. It never changes.
  final String uid;

  /// The address of the account, when it has one.
  final String? email;

  /// Whether the user has opened the link in a verification email.
  ///
  /// Security Rules see a change only in the next id token.
  final bool isEmailVerified;

  /// Whether this is a guest: the account is lost after signing out.
  final bool isAnonymous;

  /// The name in the account, when there is one.
  final String? displayName;

  /// The address of the profile picture, when there is one.
  final String? photoUrl;

  /// The phone number the user has proven to own.
  final String? phoneNumber;

  /// The ways this user can sign in, for example `password` or `google.com`.
  ///
  /// Empty for a guest.
  final Set<String> providerIds;

  /// The user of the SDK, for what this package does not cover. `null` when
  /// the user does not come from the SDK, for example in a test.
  ///
  /// Its calls throw a [FirebaseAuthException] instead of returning a failure.
  /// It does not count for the equality of two users.
  final User? nativeUser;

  @override
  bool operator ==(Object other) =>
      other is FireUser &&
      other.uid == uid &&
      other.email == email &&
      other.isEmailVerified == isEmailVerified &&
      other.isAnonymous == isAnonymous &&
      other.displayName == displayName &&
      other.photoUrl == photoUrl &&
      other.phoneNumber == phoneNumber &&
      setEquals(other.providerIds, providerIds);

  @override
  int get hashCode => Object.hash(
    uid,
    email,
    isEmailVerified,
    isAnonymous,
    displayName,
    photoUrl,
    phoneNumber,
    Object.hashAllUnordered(providerIds),
  );

  /// Only the id: a log must not collect personal data.
  @override
  String toString() => 'FireUser($uid)';
}

/// Copies what the SDK knows about [user].
FireUser fireUserOf(User user) => FireUser(
  uid: user.uid,
  email: _textOf(user.email),
  isEmailVerified: user.emailVerified,
  isAnonymous: user.isAnonymous,
  displayName: _textOf(user.displayName),
  photoUrl: _textOf(user.photoURL),
  phoneNumber: _textOf(user.phoneNumber),
  providerIds: Set.unmodifiable({
    for (final info in user.providerData) info.providerId,
  }),
  nativeUser: user,
);

/// On Windows the SDK gives an empty text for everything it does not know.
String? _textOf(String? text) => text == null || text.isEmpty ? null : text;
