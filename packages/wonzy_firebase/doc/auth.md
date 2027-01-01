# Sign in

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/auth.tr.md)

```dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wonzy_firebase/auth.dart';
```

```dart
final auth = WonzyAuth(FirebaseAuth.instance);
```

`auth.dart` is an import of its own, so an app without it has less code. The plugin
`firebase_auth` is still a dependency of every app that uses this package.

## Who is there

```dart
auth.watchUser().listen((result) {
  final user = result.dataOrNull;
  print(user == null ? 'Nobody is signed in.' : 'Hello ${user.displayName}');
});
```

`currentUser` tells the same once. `getClaims` reads the custom claims of the user, such as a role.
An app can use them to hide a button. Only Security Rules can protect the data behind it.

## Email and password

```dart
final result = await auth.signInWithEmail(email: email, password: password);
final text = switch (result) {
  FireSuccess(:final data) => 'Hello ${data.email}',
  FireFailure(:final error) => switch (error.code) {
    AuthErrorCode.invalidCredentials => 'The address or the password is wrong.',
    AuthErrorCode.tooManyRequests => 'Too many attempts. Please wait.',
    AuthErrorCode.unavailable || AuthErrorCode.timeout => 'You seem to be offline.',
    _ => 'Something went wrong. Please try again.',
  },
};
```

Registering, signing in and resetting a password never tell whether an address has an account.
Show the same text for both cases, as above, or the app tells it after all.

Other calls: `registerWithEmail`, `sendEmailVerification`, `sendPasswordReset`, `changePassword` and
`requestEmailChange`.

## Other ways to sign in

```dart
final google = await auth.signInWithProvider(FireProvider.google());
```

| | Android | iOS | macOS | Web | Windows |
|---|---|---|---|---|---|
| `FireProvider.google()` | Browser | Browser | No | Pop-up | No |
| `FireProvider.apple()` | Browser | System | System | Pop-up | No |
| `verifyPhoneNumber` | Yes | Yes | No | Yes | No |
| `signInAnonymously` | Yes | Yes | Yes | Yes | Yes |
| `signInWithCredential` | Yes | Yes | Yes | Yes | Yes |

The table comes from the code of the SDK. We have not tried these on devices yet, so the calls
that open a window or send a text message are marked `@experimental`. The documentation of Firebase only describes Google in a browser for the web. For Google with the
window of the system, use the plugin `google_sign_in` and pass its token:

```dart
final credential = FireCredential.google(idToken: idToken);
final withPlugin = await auth.signInWithCredential(credential);
```

Each provider has to be enabled in the Firebase console, and has its own
[setup](https://firebase.google.com/docs/auth/flutter/federated-auth).

## Change and delete an account

`linkWithProvider`, `linkWithCredential` and `unlink` change how somebody can sign in. A guest who
links an email address keeps the account and its data.

Firebase refuses some calls when the last sign-in is too long ago. Ask again who is there, and
repeat the call:

```dart
var deleted = await auth.deleteAccount();
if (deleted.errorOrNull?.code == AuthErrorCode.requiresRecentLogin) {
  final proof = FireCredential.email(email: email, password: password);
  final proved = await auth.reauthenticateWithCredential(proof);
  if (proved.isSuccess) deleted = await auth.deleteAccount();
}
```

`deleteAccount` only deletes the account. Delete the documents and the files of the user first,
while your Security Rules still know who it is.

## A second factor

A sign-in with the right password fails with `secondFactorRequired` when the account wants more.
`error.secondFactor` has what is needed to go on, and the documentation of `SecondFactorChallenge`
has the code. Your project needs
[Identity Platform](https://firebase.google.com/docs/auth/flutter/multi-factor), which has its own
prices. Adding a second factor to an account is not wrapped: use `nativeUser.multiFactor`.

## Wrong passwords

```dart
final patient = WonzyAuth(
  FirebaseAuth.instance,
  config: const AuthConfig(throttle: SignInThrottle()),
);
```

After five wrong passwords, the address is locked for 30 seconds on this device, and the error is
`lockedOut` with a `retryAfter`. This is a brake for a person who types, and not security: a
restart gets around it. Firebase protects the accounts, and answers with `tooManyRequests`.
