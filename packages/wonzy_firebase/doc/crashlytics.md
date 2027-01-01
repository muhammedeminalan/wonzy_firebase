# Crashlytics

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/crashlytics.tr.md)

[Crashlytics](https://firebase.google.com/docs/crashlytics) collects crashes and errors from the
devices of your users. This package does not depend on it, because it starts to collect as soon as
it is installed. This guide connects the two, without sending data of your users along.

It works on Android, iOS and macOS, and not on the web, Windows and Linux.

## Install it

```sh
flutter pub add firebase_crashlytics
flutterfire configure
```

Do not skip the second command. It adds the Crashlytics plugin to Gradle, and without that the
Android app stops when it starts, with "The Crashlytics build ID is missing". Firebase has the
[whole setup](https://firebase.google.com/docs/crashlytics/flutter/get-started), also for
[builds with `--obfuscate` or `--split-debug-info`](https://firebase.google.com/docs/crashlytics/flutter/get-deobfuscated-reports):
their stack traces cannot be read until you upload the symbols.

## What must not be sent

Crashlytics stores `toString()` of an error. For an error of this package, that is too much:

| Field | Can hold |
|---|---|
| `message` | The path of a document, a value of it, or whether an email address has an account |
| `cause` | What the SDK or your `fromDoc` threw: a value, an email address, a token of a provider |
| `FirestoreError.path` | Ids, such as the one of a user |
| `FirestoreError.reason` | Whatever you gave to `TransactionAbort` |
| `FunctionsError.details` | What your function sent |
| `toString()` | All of them but `cause` and `details` |
| `code`, `stackTrace` | No data of a user |

Other exceptions are no better. When `Image.network` fails, the text has the whole URL, and a URL of
Storage has a token: whoever has it can read the file. A `FormatException` has the text that could not
be read, and an `ArgumentError` the wrong value.

So send the code or the type, and the stack trace, and nothing else:

```dart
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
```

Add your own errors to the `switch` when their text has no data. In a build with `--obfuscate`, the
type of everything else is a few random letters. The stack trace still leads to the place.

## Errors that a call returns

A failure does not crash the app, so Crashlytics does not see it by itself. `onUnexpectedError` hears
about the ones that are bugs, such as a missing index. Being offline is none:

```dart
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
```

`FunctionsConfig` and `RemoteConfigOptions` have the same callback.

`WonzyStorage` has no such callback. Ask the error where you get it:

```dart
final result = await storage.getDownloadUrl('clubs/$clubId/logo.png');
if (result case FireFailure(:final error) when error.isUnexpected) {
  report(crashlytics, error);
}
```

They appear as "non-fatal" in the console. The device keeps the last eight of them, and sends them at
the next start of the app or with the next crash.

## Errors that nobody catches

Flutter has two places for these. `FlutterError.onError` gets what is thrown while it builds, lays
out and paints widgets, and `PlatformDispatcher.instance.onError` gets the rest, such as a future
that nobody waited for:

```dart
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
```

Firebase suggests `recordFlutterFatalError` for the first one. Do not use it: it sends the text of the
exception, and also the `context` and the information that Flutter adds. They can have the URL of an
image, or the key of a widget, which is often the id of a document.

Keep `ignore()`. When Crashlytics itself fails, its future has an error that nobody catches. It would
go to the second handler, which calls Crashlytics, and so on for ever.

Call it after Firebase has started:

```dart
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
```

In a debug build the console shows the whole error, with its message, so the handlers stay out of the
way.

## Who agreed

Crashlytics collects from every user, from the first start on, with an id of the installation. Where
your users have to agree first, switch it off in the files of the app.

`android/app/src/main/AndroidManifest.xml`, inside `<application>`:

```xml
<meta-data android:name="firebase_crashlytics_collection_enabled" android:value="false" />
```

`ios/Runner/Info.plist` and `macos/Runner/Info.plist`:

```xml
<key>FirebaseCrashlyticsCollectionEnabled</key>
<false/>
```

Then call `setCrashlyticsCollectionEnabled(true)` when the user agrees. The device remembers it, and
`false` counts from the next start of the app on. While it is off, reports stay on the device, and
they are sent when it is switched on. Call `deleteUnsentReports()` before, when the user did not agree
to that.

`setUserIdentifier`, `setCustomKey` and `log` add to every report. Never give them a name, an email
address or the path of a document. The id of Firebase Auth belongs to a person too: send it only when
your privacy policy says so.

## Try it

Throw an exception from a button in a release build, and start the app again. The report is in the
console after some minutes. To see one of this package, call `where` and `orderBy` on two fields that
have no index: it appears as `FirestoreError.failedPrecondition`.
