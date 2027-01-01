import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/src/auth/fire_provider.dart' show askProvider;

import '../support/auth_stubs.dart';

void main() {
  test('google asks for nothing more by default', () {
    final plain = FireProvider.google().nativeProvider as GoogleAuthProvider;
    final more =
        FireProvider.google(scopes: ['calendar']).nativeProvider
            as GoogleAuthProvider;

    expect(plain.providerId, 'google.com');
    expect(plain.scopes, isEmpty);
    expect(more.scopes, ['calendar']);
  });

  test('apple asks for the address and the name by default', () {
    final plain = FireProvider.apple().nativeProvider as AppleAuthProvider;
    final less =
        FireProvider.apple(scopes: []).nativeProvider as AppleAuthProvider;

    expect(plain.providerId, 'apple.com');
    expect(plain.scopes, ['email', 'name']);
    expect(less.scopes, isEmpty);
  });

  test('native keeps the provider of the SDK', () {
    final provider = FireProvider.native(MicrosoftAuthProvider());

    expect(provider.providerId, 'microsoft.com');
    expect('$provider', 'FireProvider(microsoft.com)');
  });

  group('askProvider', () {
    final provider = FireProvider.google();
    final popup = StubUserCredential(null);
    final native = StubUserCredential(null);

    Future<UserCredential> ask({required bool isWeb}) => askProvider(
      provider,
      popup: (given) async {
        expect(given, same(provider.nativeProvider));
        return popup;
      },
      native: (given) async {
        expect(given, same(provider.nativeProvider));
        return native;
      },
      isWeb: isWeb,
    );

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('opens a pop-up in a browser, on Windows too', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;

      expect(await ask(isWeb: true), same(popup));
    });

    test('uses the native flow elsewhere', () async {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ]) {
        debugDefaultTargetPlatformOverride = platform;

        expect(await ask(isWeb: false), same(native), reason: platform.name);
      }
    });

    test('does not try on Windows', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;

      expect(() => ask(isWeb: false), throwsUnsupportedError);
    });
  });
}
