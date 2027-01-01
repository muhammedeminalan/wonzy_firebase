import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:wonzy_firebase/src/auth/auth_platform.dart';

/// A provider whose own window asks the user to sign in.
final class FireProvider {
  /// Uses a provider of the SDK, for one without a constructor here, or to set
  /// its custom parameters.
  const FireProvider.native(this.nativeProvider);

  /// A Google account. [scopes] asks for more than the name, the address and
  /// the picture.
  factory FireProvider.google({List<String> scopes = const []}) {
    final provider = GoogleAuthProvider();
    scopes.forEach(provider.addScope);
    return FireProvider.native(provider);
  }

  /// An Apple account.
  ///
  /// Without `email` or `name` in [scopes], the account stays without it: Apple
  /// gives them at the first sign-in only. The address can be a relay that the
  /// user can switch off.
  factory FireProvider.apple({List<String> scopes = const ['email', 'name']}) {
    final provider = AppleAuthProvider();
    scopes.forEach(provider.addScope);
    return FireProvider.native(provider);
  }

  /// The provider of the SDK.
  final AuthProvider nativeProvider;

  /// The id, for example `google.com`.
  String get providerId => nativeProvider.providerId;

  @override
  String toString() => 'FireProvider($providerId)';
}

/// Opens the window of [provider]: [popup] in a browser, [native] elsewhere.
///
/// The SDK has different methods for the two, and each throws on the other
/// platform.
Future<UserCredential> askProvider(
  FireProvider provider, {
  required Future<UserCredential> Function(AuthProvider provider) popup,
  required Future<UserCredential> Function(AuthProvider provider) native,
}) {
  if (isWeb) return popup(provider.nativeProvider);
  if (defaultTargetPlatform == TargetPlatform.windows) {
    // The SDK fails there with 'unknown-error', which says nothing.
    throw UnsupportedError('Windows cannot open the window of a provider.');
  }
  return native(provider.nativeProvider);
}
