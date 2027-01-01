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

- [Who is there](#who-is-there)
- [Email and password](#email-and-password)
- [Guests](#guests)
- [Other ways to sign in](#other-ways-to-sign-in)
- [Phone](#phone)
- [Change and delete an account](#change-and-delete-an-account)
- [A second factor](#a-second-factor)
- [Roles](#roles)
- [Sign out](#sign-out)
- [Settings](#settings)
- [Wrong passwords](#wrong-passwords)
- [What the codes mean](#what-the-codes-mean)

## Who is there

```dart
auth.watchUser().listen((result) {
  switch (result) {
    case FireSuccess(data: final user?):
      print('Hello ${user.displayName}');
    case FireSuccess():
      print('Nobody is signed in.');
    case FireFailure(:final error):
      print('We do not know: ${error.code.name}');
  }
});
```

`watchUser` starts with the state of now and goes on with each change. An error is an event too,
and the stream goes on: it does not mean that nobody is signed in. `currentUser` tells the same
once. A `FireUser` has:

| Property | Tells |
|---|---|
| `uid` | The id of the account. It never changes, so use it in your documents |
| `email`, `isEmailVerified` | The address, and whether the user has opened the link in the email |
| `displayName`, `photoUrl`, `phoneNumber` | What the account has, or `null` |
| `isAnonymous` | This is a guest |
| `providerIds` | The ways to sign in, such as `password` or `google.com` |
| `nativeUser` | The `User` of the SDK, for what is not covered here. Its calls throw |

It is a snapshot: it does not change when the account does. `reload` asks the server for the
newest one.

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

The codes do not tell whether an address has an account: a wrong password and an unknown address
are both `invalidCredentials`. Show the same text for both, as above, or the app tells it after
all. Two things still tell it: `userDisabled`, and registering, because a success says that the
address was free.

A new account, and the email that proves the address:

```dart
final registered = await auth.registerWithEmail(
  email: email,
  password: password,
);
final problem = switch (registered.errorOrNull?.code) {
  null => null,
  AuthErrorCode.invalidEmail => 'This is not an email address.',
  AuthErrorCode.weakPassword => 'Please choose a longer password.',
  AuthErrorCode.invalidCredentials =>
    'We could not create this account. If you have one, sign in.',
  _ => 'Something went wrong. Please try again.',
};
if (registered.isSuccess) {
  final sent = await auth.sendEmailVerification();
  if (sent.isSuccess) print('Open the link that we have sent to you.');
}
```

Nothing tells the app when the user opens the link. Ask when the app comes back to the front:

```dart
final now = await auth.reload();
if (now.dataOrNull?.isEmailVerified ?? false) {
  print('Your address is verified.');
}
```

Security Rules see the old token for up to an hour. If a rule checks the address, call
`getClaims(forceRefresh: true)` as well.

A forgotten password:

```dart
final sent = await auth.sendPasswordReset(email);
if (sent.isSuccess) {
  print('If there is an account, we have sent a link to it.');
}
```

It succeeds without an account too. `sendEmailVerification` fails with `tooManyRequests` when it
is called too often.

## Guests

```dart
final guest = await auth.signInAnonymously();
```

A guest has an id and can own documents, before the user says who they are. Signing out loses the
account for good, so let the guest [link](#change-and-delete-an-account) a way to sign in first.
Somebody who is a guest already stays the same guest, and any other user is replaced by a new one.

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
that open a window or send a text message are marked `@experimental`. The documentation of
Firebase only describes Google in a browser for the web. For Google with the window of the system,
use the plugin `google_sign_in` and pass its token:

```dart
final credential = FireCredential.google(idToken: idToken);
final withPlugin = await auth.signInWithCredential(credential);
```

Each provider has to be enabled in the Firebase console, and has its own
[setup](https://firebase.google.com/docs/auth/flutter/federated-auth).

On iOS, `signInWithProvider` loses most codes for every provider but Apple: a second factor, a
disabled account and no network are all `unknown` there, so nobody with a second factor can sign
in this way. `signInWithCredential` does not have this problem.

There are two kinds of proof. A `FireProvider` opens a window that asks the user. A
`FireCredential` is a token or a password that the app has already:

| Create | For |
|---|---|
| `FireProvider.google(scopes: [...])` | Google. `scopes` asks for more than name, address and picture |
| `FireProvider.apple(scopes: [...])` | Apple. Without other `scopes` it asks for the address and the name, which Apple only gives the first time |
| `FireProvider.native(provider)` | Every other provider of the SDK, such as `GithubAuthProvider()` |
| `FireCredential.email(email: ..., password: ...)` | To link an address, or to prove again who is there |
| `FireCredential.google(idToken: ..., accessToken: ...)` | The token of the plugin `google_sign_in` |
| `FireCredential.apple(idToken: ..., rawNonce: ...)` | The token of a plugin for Apple. `rawNonce` is the text whose SHA-256 hash the app has sent to Apple |
| `FireCredential.native(credential)` | Every other credential of the SDK |

Both have a `providerId`, and the object of the SDK in `nativeProvider` or `nativeCredential`. A
credential is a secret: do not keep it, and do not log it. Most of them work only once.

What to expect from a window:

```dart
if (google case FireFailure(:final error)) {
  final hint = switch (error.code) {
    AuthErrorCode.cancelled => null, // The user closed it. Say nothing.
    AuthErrorCode.popupBlocked => 'Please allow pop-ups for this page.',
    AuthErrorCode.accountExistsWithDifferentCredential =>
      'Sign in as you did before. You can add Google afterwards.',
    _ => 'Something went wrong. Please try again.',
  };
  if (hint != null) print(hint);
}
```

## Phone

`verifyPhoneNumber` sends an SMS and returns a `PhoneVerification`. The code of the user makes a
credential of it:

```dart
switch (await auth.verifyPhoneNumber('+905551112233')) {
  case FireSuccess(data: final verification):
    final code = await askForCode(); // A screen of your app.
    final user = await auth.signInWithCredential(verification.withCode(code));
    if (user.errorOrNull?.code == AuthErrorCode.invalidVerificationCode) {
      print('The code is wrong.');
    }
  case FireFailure(:final error):
    print(
      error.code == AuthErrorCode.invalidPhoneNumber
          ? 'Please begin with the code of your country, such as +90.'
          : 'We could not send the message.',
    );
}
```

To send the message again, pass the first verification. Without it, Android sends none for a
while:

```dart
final second = await auth.verifyPhoneNumber(phoneNumber, resend: verification);
```

| Property of `PhoneVerification` | Tells |
|---|---|
| `automatic` | A future. On Android it completes with the credential when the phone has read the message by itself, or with `null` after 30 seconds. Elsewhere with `null` at once. Not for a second factor |
| `verificationId` | What the SDK calls this message. `null` when Android needed none: then no message comes, so use `automatic` and do not ask for a code |
| `resendToken` | What Android needs to send another one. `resend` uses it |

A message can cost money, and your project needs a
[setup](https://firebase.google.com/docs/auth/flutter/phone-auth) for it.

## Change and delete an account

`linkWithProvider`, `linkWithCredential` and `unlink` change how somebody can sign in. A guest who
links an email address keeps the account and its data:

```dart
final linked = await auth.linkWithCredential(
  FireCredential.email(email: email, password: password),
);
final withGoogle = await auth.linkWithProvider(FireProvider.google());
final without = await auth.unlink('google.com');
```

An email address that is taken fails with `invalidCredentials`, as when registering. A Google or
Apple account or a phone number of another user fails with `credentialAlreadyInUse`, and one whose
address belongs to another user with `accountExistsWithDifferentCredential`. What is linked
already fails with `providerAlreadyLinked`, and `unlink` without it with `providerNotLinked`. Keep
one way to sign in, or the user cannot come back.

```dart
final changed = await auth.changePassword(newPassword);
final asked = await auth.requestEmailChange(newEmail);
if (asked.isSuccess) {
  print('Open the link that we have sent to the new address.');
}
```

`changePassword` ends all other sessions. `requestEmailChange` changes nothing until the user
opens the link, and ends all sessions then. It also succeeds when the address belongs to another
account. No email is sent then.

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

This is true for `deleteAccount`, `changePassword` and `requestEmailChange`. For a user without a
password, `reauthenticateWithProvider` opens the window of the provider. Another account than the
one that is signed in fails with `userMismatch`, and another email address with
`invalidCredentials`, like a wrong password. With a second factor, the proof fails with
`secondFactorRequired`: do the [second step](#a-second-factor), and then repeat the call.

`deleteAccount` only deletes the account. To delete the documents and the files of the user too,
ask again who is there, delete them while your Security Rules still know who it is, and call
`deleteAccount` last. In another order, a `requiresRecentLogin` leaves an account without its
data. An app with Sign in with Apple also has to revoke the token of Apple:
`nativeAuth.revokeTokenWithAuthorizationCode`.

## A second factor

A sign-in with the right password fails with `secondFactorRequired` when the account wants more.
`error.secondFactor` is a `SecondFactorChallenge`, which has what is needed to go on:

```dart
Future<AuthResult<FireUser>> signInWithTwoSteps() async {
  final first = await auth.signInWithEmail(email: email, password: password);
  final challenge = first.errorOrNull?.secondFactor;
  if (challenge == null) return first;
  // With more than one factor, let the user choose.
  switch (challenge.factors.first) {
    case final PhoneSecondFactor factor:
      print('We send a message to ${factor.phoneNumber}.');
      switch (await auth.sendSecondFactorCode(challenge, factor: factor)) {
        case FireSuccess(data: final verification):
          return auth.confirmSecondFactorSms(
            challenge,
            verification: verification,
            smsCode: await askForCode(),
          );
        case FireFailure(:final error):
          return FireFailure(error);
      }
    case final TotpSecondFactor factor:
      return auth.confirmSecondFactorTotp(
        challenge,
        factor: factor,
        code: await askForCode(), // From the authenticator app.
      );
  }
}
```

A wrong code fails with `invalidVerificationCode`, and the user can try again with the same
challenge. On iPhones and Macs, being offline gives this code as well. When the right code fails
too, start again with the password. A `SecondFactor` has a `displayName` that the user gave it,
such as "Work phone". `sendSecondFactorCode` takes `resend`, as `verifyPhoneNumber` does.

`factors` can be empty when the app is older than a new kind of factor, and `.first` throws then.
Outside of an example, end the `switch` with `_`: a later version can add another `SecondFactor`.
None of this works on Windows, and the web gives no `secondFactor` after
`reauthenticateWithProvider`.

Your project needs [Identity
Platform](https://firebase.google.com/docs/auth/flutter/multi-factor), which has its own prices.
Adding a second factor to an account is not wrapped: use `nativeUser?.multiFactor`.
`nativeResolver` of the challenge and `nativeFactor` of a factor are the objects of the SDK.

## Roles

`getClaims` reads the custom claims that your server has set, such as a role:

```dart
final claims = (await auth.getClaims()).dataOrNull;
if (claims?.isTrue('admin') ?? false) {
  print('You can see the admin page.');
}
final level = claims?.value<num>('level');
```

The `AuthClaims` have `isTrue`, `value` with the type that you expect, and `all`. An app can use
them to hide a button. Only Security Rules can protect the data behind it. A claim that was just
set is missing for up to an hour, unless you ask for a new token with `getClaims(forceRefresh:
true)`.

`getClaims` works offline while the kept token is valid. On Windows it needs `firebase_auth`
7.2.0, and `reauthenticateWithCredential` needs 6.7.0. In a test, `AuthClaims({'admin': true})`
creates the claims.

## Sign out

```dart
final signedOut = await auth.signOut();
```

It works offline, and succeeds when nobody is signed in. If you keep documents in a `FireCache`,
call `fire.clearCache()` as well.

## Settings

```dart
final withSettings = WonzyAuth(
  firebaseAuth,
  config: AuthConfig(
    timeout: const Duration(seconds: 20),
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

| Setting of `AuthConfig` | Default | What it does |
|---|---|---|
| `timeout` | 15 seconds | How long a call waits for the server. The call itself goes on: a sign-in can still get through later, and `watchUser` says so. Calls that wait for the user have no limit |
| `onUnexpectedError` | Nothing | Hears of every error with `isUnexpected`: `misconfigured`, `unsupportedPlatform` and `unknown` |
| `throttle` | Nothing | See [Wrong passwords](#wrong-passwords) |

`auth.nativeAuth` is the `FirebaseAuth` of the SDK, for what is not covered here. Its calls throw
a `FirebaseAuthException`.

## Wrong passwords

```dart
final patient = WonzyAuth(
  FirebaseAuth.instance,
  config: const AuthConfig(throttle: SignInThrottle()),
);
```

After five wrong passwords in a row, each less than 30 seconds after the one before, the address
is locked for 30 seconds on this device. The error is `lockedOut` then, with a `retryAfter`. This
is a brake for a person who types, and not security: a restart gets around it. Firebase protects
the accounts, and answers with `tooManyRequests`. `SignInThrottle(maxFailures: 3, lockout:
Duration(minutes: 1))` changes the numbers: `lockout` is both times. The `clock` of `WonzyAuth`
lets a test skip them.

## What the codes mean

| Code | Means | What to show |
|---|---|---|
| `invalidCredentials` | A wrong password, an unknown address, a token that has expired, or an address that is taken. One code on purpose | The same text for all of them |
| `invalidEmail`, `invalidPhoneNumber` | The text is not an address or a number | A hint next to the field |
| `weakPassword` | The password does not meet the rules of the project | The rules. Without any, 6 characters |
| `invalidVerificationCode` | The code of the message or the app is wrong or has expired. In a second step on iPhones and Macs anything else too, such as no network | Let the user type it again |
| `userDisabled` | You have disabled the account | How to reach you |
| `tooManyRequests`, `lockedOut` | Firebase or this app makes the user wait | Ask to wait. `lockedOut` has `retryAfter` |
| `unavailable`, `timeout` | The server did not answer | Ask to check the connection |
| `unauthenticated` | Nobody is signed in, or the session has ended | The screen to sign in |
| `requiresRecentLogin` | The last sign-in is too long ago for this | Ask again who is there |
| `userMismatch` | The proof belongs to another account | Ask for the right account |
| `cancelled` | The user closed the window | Nothing |
| `popupBlocked` | The browser blocked the window | Ask to allow pop-ups |
| `credentialAlreadyInUse` | Another user has this account or number | Offer to sign in with it |
| `accountExistsWithDifferentCredential` | The address has an account with another way to sign in | Ask to use that way, and link afterwards |
| `providerAlreadyLinked`, `providerNotLinked` | There is nothing to link or to unlink | Nothing, or the list of ways again |
| `secondFactorRequired` | The password was right, and there is a second step | The second step |
| `blockedByProject` | A function of your project said no, or signing up is closed | Your own text |
| `misconfigured` | Something is missing in the console or in the app | `message` says what. Fix it |
| `unsupportedPlatform` | The platform has no such call | Another way to sign in |
| `unknown` | Anything else | Look at `cause` |

`message` and `cause` are for logs only. They can say whether an account exists, and hold an
address or a token.
