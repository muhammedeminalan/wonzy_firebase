import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

/// A user of the SDK. Whatever is not overridden throws.
class StubUser extends Fake implements User {
  StubUser({
    this.uid = 'u1',
    this.email,
    this.emailVerified = false,
    this.isAnonymous = false,
    this.displayName,
    this.photoURL,
    this.phoneNumber,
    List<String> providers = const [],
  }) : providerData = [for (final id in providers) StubUserInfo(id)];

  @override
  final String uid;

  @override
  final String? email;

  @override
  final bool emailVerified;

  @override
  final bool isAnonymous;

  @override
  final String? displayName;

  @override
  final String? photoURL;

  @override
  final String? phoneNumber;

  @override
  final List<UserInfo> providerData;
}

/// One way in which a [StubUser] can sign in.
class StubUserInfo extends Fake implements UserInfo {
  StubUserInfo(this.providerId);

  @override
  final String providerId;
}
