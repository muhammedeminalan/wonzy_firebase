# App Check

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/app-check.tr.md)

Your Firebase keys are in every copy of your app, so anybody can take them out and call your project
with a script. App Check lets Android, Apple or reCAPTCHA confirm that a call comes from your real
app, and Firebase rejects the other ones. It works for Firestore, Storage, Auth (a preview),
Realtime Database and callable functions.

It does not replace the rest:

- **Security Rules** decide what a user may do. Somebody can use your real app to do harm.
- **Auth** says who the user is. App Check only says which app it is.
- It stops many scripts and not every one, as the
  [documentation](https://firebase.google.com/docs/app-check) says.

This package does not wrap App Check, and does not need to: the plugin has one call to make, and
Firebase adds the proof to the calls of the other products by itself.

## Before you add the plugin

`firebase_app_check` acts on iOS and macOS as soon as it is installed. Until you call `activate()`,
it asks Apple for DeviceCheck tokens whenever another product sends something. So add the package and
the call in the same change, and remove both together.

In the Firebase console, under Security > App Check > Apps,
[register every app](https://firebase.google.com/docs/app-check/flutter/default-providers) of the
project, also the ones that are not made with Flutter.

| Platform | Provider | It needs |
|---|---|---|
| Android | [Play Integrity](https://firebase.google.com/docs/app-check/android/play-integrity-provider) | The SHA-256 of the certificate that Google Play signs with, and the Cloud project linked in the Play Console |
| iOS, macOS | [App Attest](https://firebase.google.com/docs/app-check/ios/app-attest-provider), or [DeviceCheck](https://firebase.google.com/docs/app-check/ios/devicecheck-provider) where a device has no App Attest | The App Attest capability in Xcode with the environment `production`, and a DeviceCheck key from Apple |
| Web | [reCAPTCHA Enterprise](https://firebase.google.com/docs/app-check/web/recaptcha-enterprise-provider) | A site key for your domain. Never add `localhost` to it |
| Windows | None. `WindowsCustomProvider` takes tokens from a server of yours | That server, with the Admin SDK |

Play Integrity, App Attest and reCAPTCHA have
[limits and prices](https://firebase.google.com/docs/app-check#quotas_limits) of their own.

## Activate it

```dart
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
```

```dart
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
```

Call it right after `Firebase.initializeApp()`, and before anything reads a document or asks who is
signed in:

```dart
Future<void> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await activateAppCheck(FirebaseAppCheck.instance);
}
```

`activate()` chooses the provider. It does not wait for a proof, so it also works offline.

**On the web it also remembers it.** The plugin stores the provider and the key in the browser, and at
the next visit `Firebase.initializeApp()` starts App Check with them, before your code runs. When you
change the key or the provider, each user who comes back has the old one running. `activate()` then
fails with `already-initialized`, and the new key counts from the visit after that. So:

- Keep the `catch` above. Without it, the app of these users does not start.
- Delete the old key only when nobody uses it any more.
- To stop using App Check, it is not enough to remove the call. Remove the plugin too.

**On Windows, do not call it in a release build** unless you have a `WindowsCustomProvider`. Without
`providerWindows`, `activate()` takes the `WindowsDebugProvider`, in every build. And do not enforce
App Check for a product that your Windows app uses without one.

Two things make iOS and macOS ignore your choice:

- `FirebaseApp.configure()` in `AppDelegate`. Leave it out: `Firebase.initializeApp()` does it.
- Flutter 3.50 or later with `firebase_app_check` older than 0.5.2.

## Simulators, emulators and CI

They cannot prove that they are real. A debug build uses a debug token instead, which you register
in the console under App Check > Apps > Manage debug tokens.

- **On your machine:** start the app without a token. The SDK makes one and writes it to the log of
  Xcode, to logcat or to the console of the browser. Register it once.
- **In CI:** create a token in the console, and keep it in the secrets of the CI service:

  ```sh
  flutter test integration_test --dart-define=APP_CHECK_DEBUG_TOKEN="$APP_CHECK_DEBUG_TOKEN"
  ```

Whoever has a debug token gets past App Check from any machine. So:

- **Never in a release build.** `kDebugMode` is a constant, so the compiler leaves the debug
  providers and the token out of a release and a profile build. Do not replace it by a setting that
  is read while the app runs, and do not pass the token to a release build.
- **Never in the repository**, also not in `launch.json` or in a file for `--dart-define-from-file`
  that is committed.
- One token for each person and each CI service. Delete it in the console when it is not needed, or
  when somebody else may have seen it.

## Turn it on without locking anybody out

After the steps above nothing is rejected yet. That starts with *enforcement*, which you switch on
for each product. From then on, every version of your app without App Check stops working, and that
cannot be repaired with an update that the users do not install. So:

1. Register all apps, and release a version that calls `activate()`.
2. Wait. The console shows for each product how many requests are
   [verified](https://firebase.google.com/docs/app-check/monitor-metrics). *Outdated client* are your
   users with an old version.
3. Ask these users to update. A "please update" screen has to be in the app before you need it.
4. When almost all requests are verified,
   [enforce](https://firebase.google.com/docs/app-check/enable-enforcement) one product. It can take
   15 minutes. Look at the numbers and at your support for some days before the next one.
   Auth last: without it nobody can sign in.
5. Callable functions are not in that list. Each one has its own switch in its code,
   [`enforceAppCheck`](https://firebase.google.com/docs/app-check/cloud-functions).

An app that nobody uses yet can skip steps 2 and 3.

## What a rejected call looks like

No product says clearly that it was App Check:

| Product | Android, iOS, macOS | Web |
|---|---|---|
| Firestore | `permissionDenied`, as from Security Rules | The same |
| Storage | `unauthenticated` | `permissionDenied` |
| Auth | `unknown`, with "Firebase App Check token is invalid" in `message` | `unknown`. The exception in `cause` has the code `firebase-app-check-token-is-invalid.` |
| Functions | `unauthenticated`, a code of the SDK | The same |

- **Do not sign the user out because of `unauthenticated` alone.** Signing in again does not help
  here. `WonzyAuth.currentUser` says whether somebody is signed in.
- Auth returns `unknown`, so `AuthConfig.onUnexpectedError` hears about it. The other products say
  nothing there, because such a code is normal. Watch the numbers in the console.
- A write to Firestore that was made offline is rejected when it is sent. `WriteReceipt.settled`
  tells you, see
  [offline writes](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.md).
- A device that cannot get a proof still sends its calls. They only fail once you enforce.

The table comes from the source of the SDKs and from reports of other developers. We have not tried
it with a project that enforces App Check.
