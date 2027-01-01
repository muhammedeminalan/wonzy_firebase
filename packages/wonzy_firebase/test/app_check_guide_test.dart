// The code of doc/app-check.md, compiled, and the codes of its table.

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/storage.dart';

import 'support/auth_stubs.dart';
import 'support/firestore_stubs.dart';
import 'support/snippets.dart';
import 'support/storage_stubs.dart' show StubStorage, storageException;

Future<void> activateAppCheck(FirebaseAppCheck appCheck) async {
  const given = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');
  final debugToken = given.isEmpty ? null : given;
  try {
    await appCheck.activate(
      providerAndroid: kDebugMode
          ? AndroidDebugProvider(debugToken: debugToken)
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? AppleDebugProvider(debugToken: debugToken)
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      providerWeb: kDebugMode
          ? WebDebugProvider(debugToken: debugToken)
          : ReCaptchaEnterpriseProvider('your-site-key'),
    );
  } on FirebaseException catch (error) {
    // Web: the browser knows another key from the last visit. See below.
    if (error.code != 'already-initialized') rethrow;
  }
}

Future<void> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await activateAppCheck(FirebaseAppCheck.instance);
}

/// As `flutterfire configure` writes it.
abstract final class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'key',
    appId: 'app',
    messagingSenderId: 'sender',
    projectId: 'demo-project',
  );
}

/// Fails every call with an error. Without a signature of its own, because
/// `activate` has other parameters in firebase_app_check 0.4.8.
final class _StubAppCheck implements FirebaseAppCheck {
  _StubAppCheck(this._error);

  final FirebaseException _error;
  Object? provider;

  @override
  Object? noSuchMethod(Invocation invocation) {
    provider = invocation.namedArguments[#providerWeb];
    return Future<void>.error(_error);
  }
}

void main() {
  const guide = 'doc/app-check.md';

  test('every block is in this file', () {
    expectSnippets(guide, sources: ['test/app_check_guide_test.dart']);
  });

  test('the code gets as far as asking for an app', () {
    expect(start, throwsA(isA<Exception>()));
  });

  test('the app starts when the browser remembers another key', () async {
    FirebaseException error(String code) =>
        FirebaseException(plugin: 'firebase_app_check', code: code);

    // What firebase_app_check_web makes of ALREADY_INITIALIZED.
    final sdk = _StubAppCheck(error('already-initialized'));
    await activateAppCheck(sdk);
    expect(sdk.provider, isA<WebDebugProvider>());

    await expectLater(
      activateAppCheck(_StubAppCheck(error('unknown'))),
      throwsA(isA<FirebaseException>()),
    );
  });

  // The codes are the ones that the SDKs make of a rejection. Sources: for
  // Storage StorageError.swift, StorageException (Android) and `requests.ts`
  // (web), for Auth AuthErrors.swift, FlutterFirebaseAuthPluginException.kt and
  // `_performFetchWithErrorHandling` (web).
  group('a rejected call has the code of the table', () {
    test('from Firestore', () async {
      final clubs = CollectionRef<Json>(
        WonzyFire(
          StubFirestore(
            onCollection: () => StubCollection(
              StubDocument(onGet: (_) => throw sdkError('permission-denied')),
            ),
          ),
        ),
        path: 'clubs',
        fromDoc: (doc) => doc.data,
        toMap: (club) => club,
      );

      final result = await clubs.get('a');

      expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
      expectText(guide, '| Firestore | `permissionDenied`, ');
    });

    test('from Storage', () async {
      Future<StorageErrorCode?> codeOf(String sdkCode) async {
        final sdk = StubStorage();
        sdk.at('a.jpg').onGetDownloadUrl = () =>
            throw storageException(sdkCode);
        final result = await WonzyStorage(sdk).getDownloadUrl('a.jpg');
        return result.errorOrNull?.code;
      }

      expect(await codeOf('unauthenticated'), StorageErrorCode.unauthenticated);
      expect(
        await codeOf('unauthorized-app'),
        StorageErrorCode.permissionDenied,
      );
      expectText(guide, '| Storage | `unauthenticated` | `permissionDenied` |');
    });

    test('from Auth, which reports it as unexpected', () async {
      final reported = <AuthErrorCode>[];
      final sdk = StubAuth();
      final auth = WonzyAuth(
        sdk,
        config: AuthConfig(onUnexpectedError: (e) => reported.add(e.code)),
      );
      const rejected = 'Firebase App Check token is invalid';
      const webCode = 'firebase-app-check-token-is-invalid.';

      for (final error in [
        // iOS and macOS, Android, web.
        FirebaseAuthException(code: 'internal-error', message: '[ $rejected ]'),
        FirebaseAuthException(code: 'unknown', message: '[ $rejected ]'),
        FirebaseAuthException(code: webCode, message: 'Error'),
      ]) {
        sdk.script.error = error;
        final result = await auth.signInAnonymously();
        expect(result.errorOrNull?.code, AuthErrorCode.unknown);
      }

      expect(reported, hasLength(3));
      expectText(guide, '| Auth | `unknown`, with "$rejected" in `message`');
      expectText(guide, '`$webCode`');
    });
  });
}
