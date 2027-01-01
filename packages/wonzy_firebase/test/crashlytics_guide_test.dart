// The code of doc/crashlytics.md, compiled and run with a double of Crashlytics.

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/auth.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/functions.dart';
import 'package:wonzy_firebase/remote_config.dart';
import 'package:wonzy_firebase/storage.dart';

import 'support/snippets.dart';
import 'support/storage_stubs.dart' show StubStorage, storageException;

/// What may leave the device.
String withoutData(Object error) => switch (error) {
  FirestoreError(:final code) => 'FirestoreError.${code.name}',
  AuthError(:final code) => 'AuthError.${code.name}',
  StorageError(:final code) => 'StorageError.${code.name}',
  FunctionsError(:final code) => 'FunctionsError.${code.name}',
  RemoteConfigError(:final code) => 'RemoteConfigError.${code.name}',
  // Dart writes these texts, about types and numbers.
  TypeError() || RangeError() => '$error',
  _ => '${error.runtimeType}',
};

void report(FirebaseCrashlytics crashlytics, FireError error) {
  // For you: the message has the link that creates a missing index.
  if (kDebugMode) debugPrint('$error');
  crashlytics.recordError(withoutData(error), error.stackTrace).ignore();
}

void handleErrors(FirebaseCrashlytics crashlytics) {
  FlutterError.onError = (details) {
    // An image that could not be loaded, for example. Nothing is broken.
    if (details.silent) return;
    crashlytics
        .recordError(withoutData(details.exception), details.stack, fatal: true)
        .ignore();
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    crashlytics
        .recordError(withoutData(error), stackTrace, fatal: true)
        .ignore();
    return true;
  };
}

/// Crashlytics works on Android, iOS and macOS.
bool get hasCrashlytics =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };

Future<void> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (hasCrashlytics && !kDebugMode) {
    handleErrors(FirebaseCrashlytics.instance);
  }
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

/// Writes down what would be sent, like the plugin: the texts of the exception,
/// of the reason and of the information.
final class StubCrashlytics extends Fake implements FirebaseCrashlytics {
  final sent = <(String, StackTrace?, bool)>[];

  @override
  Future<void> recordError(
    dynamic exception,
    StackTrace? stack, {
    dynamic reason,
    Iterable<Object> information = const [],
    bool? printDetails,
    bool fatal = false,
  }) async {
    sent.add(([exception, ?reason, ...information].join(', '), stack, fatal));
    throw StateError('Crashlytics is broken.');
  }

  @override
  Future<void> recordFlutterFatalError(FlutterErrorDetails details) =>
      recordError(
        details.exceptionAsString(),
        details.stack,
        reason: details.context,
        information: details.informationCollector?.call() ?? [],
        fatal: true,
      );
}

/// What [handleErrors] sets. The test keeps its own handlers.
(FlutterExceptionHandler, bool Function(Object, StackTrace)) handlers(
  StubCrashlytics crashlytics,
) {
  final flutterBefore = FlutterError.onError;
  final platformBefore = PlatformDispatcher.instance.onError;
  handleErrors(crashlytics);
  final result = (FlutterError.onError!, PlatformDispatcher.instance.onError!);
  FlutterError.onError = flutterBefore;
  PlatformDispatcher.instance.onError = platformBefore;
  return result;
}

void main() {
  const guide = 'doc/crashlytics.md';
  final trace = StackTrace.fromString('the line');
  late StubCrashlytics crashlytics;

  setUp(() => crashlytics = StubCrashlytics());

  /// For a test that calls [report], which prints in a debug build.
  void mute() {
    final printBefore = debugPrint;
    debugPrint = (_, {wrapWidth}) {};
    addTearDown(() => debugPrint = printBefore);
  }

  test('every block is in this file', () {
    expectSnippets(guide, sources: ['test/crashlytics_guide_test.dart']);
  });

  test('the code that needs an app gets as far as asking for it', () {
    void create() {
      final crashlytics = FirebaseCrashlytics.instance;
      final fire = WonzyFire(
        FirebaseFirestore.instance,
        config: FireConfig(
          onUnexpectedError: (error) => report(crashlytics, error),
        ),
      );
      final auth = WonzyAuth(
        FirebaseAuth.instance,
        config: AuthConfig(
          onUnexpectedError: (error) => report(crashlytics, error),
        ),
      );
      fail('$fire and $auth need an app.');
    }

    expect(
      create,
      throwsA(isA<FirebaseException>().having((e) => e.code, 'code', 'no-app')),
    );
    expect(start, throwsA(isA<Exception>()));
  });

  test('sends the code and the stack trace, and no data', () {
    mute();
    for (final (error, text) in <(FireError, String)>[
      (
        FirestoreError(
          FirestoreErrorCode.parse,
          message: 'secret',
          path: 'users/secret',
          reason: 'secret',
          cause: 'secret',
          stackTrace: trace,
        ),
        'FirestoreError.parse',
      ),
      (
        AuthError(
          AuthErrorCode.unknown,
          message: 'secret',
          cause: 'secret',
          stackTrace: trace,
        ),
        'AuthError.unknown',
      ),
      (
        StorageError(
          StorageErrorCode.corrupted,
          message: 'secret',
          cause: 'secret',
          stackTrace: trace,
        ),
        'StorageError.corrupted',
      ),
      (
        FunctionsError(
          FunctionsErrorCode.internal,
          function: 'secret',
          message: 'secret',
          details: 'secret',
          stackTrace: trace,
        ),
        'FunctionsError.internal',
      ),
      (
        RemoteConfigError(
          RemoteConfigErrorCode.invalidValue,
          message: 'secret',
          cause: 'secret',
          stackTrace: trace,
        ),
        'RemoteConfigError.invalidValue',
      ),
    ]) {
      crashlytics.sent.clear();
      report(crashlytics, error);
      expect(crashlytics.sent, [(text, trace, false)]);
    }
  });

  test('sends the type of another error, and the text of Dart', () {
    const Object value = 1;
    expect(
      () => value as String,
      throwsA(
        isA<TypeError>().having(withoutData, 'text', contains("type 'int' is")),
      ),
    );
    for (final (error, text) in [
      (const FormatException('bad', 'secret'), 'FormatException'),
      (ArgumentError.value('secret', 'email'), 'ArgumentError'),
      ('secret', 'String'),
      (RangeError.index(3, [1]), contains('less than 1: 3')),
    ]) {
      expect(withoutData(error), text);
    }
  });

  test('a text of an error has what the table says', () {
    const error = FirestoreError(
      FirestoreErrorCode.parse,
      message: 'a message',
      path: 'users/u1',
      reason: 'a reason',
      cause: 'a cause',
    );
    expect('$error', allOf(contains('a message'), contains('users/u1')));
    expect('$error', allOf(contains('a reason'), isNot(contains('a cause'))));
  });

  test('sends an unexpected error of Storage', () async {
    mute();
    const clubId = 'c1';
    final sdk = StubStorage();
    final storage = WonzyStorage(sdk);

    Future<void> showLogo() async {
      final result = await storage.getDownloadUrl('clubs/$clubId/logo.png');
      if (result case FireFailure(:final error) when error.isUnexpected) {
        report(crashlytics, error);
      }
    }

    final logo = sdk.at('clubs/$clubId/logo.png')
      ..onGetDownloadUrl = () => throw storageException('object-not-found');
    await showLogo();
    expect(crashlytics.sent, isEmpty);

    logo.onGetDownloadUrl = () => throw storageException('quota-exceeded');
    await showLogo();
    expect(crashlytics.sent.single.$1, 'StorageError.quotaExceeded');
  });

  test('sends what nobody catches, once and without data', () async {
    final (onFlutterError, onPlatformError) = handlers(crashlytics);
    const secret = FirestoreError(
      FirestoreErrorCode.parse,
      path: 'users/secret',
    );

    onFlutterError(
      FlutterErrorDetails(
        exception: secret,
        stack: trace,
        context: ErrorDescription("building ClubTile-[<'secret'>]"),
        informationCollector: () => [ErrorDescription('secret')],
      ),
    );
    expect(onPlatformError(secret, trace), isTrue);
    expect(onPlatformError(const FormatException('secret'), trace), isTrue);
    // An error of Crashlytics that nobody ignores would fail this test.
    await pumpEventQueue();

    expect(crashlytics.sent, [
      ('FirestoreError.parse', trace, true),
      ('FirestoreError.parse', trace, true),
      ('FormatException', trace, true),
    ]);
  });

  testWidgets('sends no download URL of an image', (tester) async {
    final (onFlutterError, _) = handlers(crashlytics);
    final failed = <FlutterErrorDetails>[];
    final before = FlutterError.onError;
    FlutterError.onError = failed.add;
    // Every request in a widget test has the answer 400.
    await tester.pumpWidget(
      Image.network('https://example.com/o/logo.png?token=secret'),
    );
    await tester.pumpAndSettle();
    FlutterError.onError = before;

    final details = failed.single;
    // What recordFlutterFatalError would send.
    crashlytics.recordFlutterFatalError(details).ignore();
    expect(crashlytics.sent.single.$1, contains('token=secret'));

    crashlytics.sent.clear();
    onFlutterError(details);
    expect(crashlytics.sent, isEmpty);
    onFlutterError(details.copyWith(silent: false));
    expect(crashlytics.sent.single.$1, 'NetworkImageLoadException');
  });

  test('knows where Crashlytics works', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final platforms = [
      for (final platform in TargetPlatform.values)
        if ((debugDefaultTargetPlatformOverride = platform) == platform &&
            hasCrashlytics)
          platform,
    ];
    expect(platforms, [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ]);
  });
}
