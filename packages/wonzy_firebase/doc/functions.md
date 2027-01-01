# Call a function

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/functions.tr.md)

```dart
import 'package:cloud_functions/cloud_functions.dart';
import 'package:wonzy_firebase/functions.dart';
```

```dart
final functions = WonzyFunctions(
  FirebaseFunctions.instanceFor(region: 'europe-west1'),
);
```

The region has to be the one of the function. `FirebaseFunctions.instance` stands for `us-central1`.
For functions in two regions, create two of these.

`functions.dart` is an import of its own, so an app without it has less code. The plugin
`cloud_functions` is still a dependency of every app that uses this package. It sends nothing until
you call a function. On Android it adds the permissions `WAKE_LOCK` and
`com.google.android.c2dm.permission.RECEIVE` to the app.

- [Declare it once, call it anywhere](#declare-it-once-call-it-anywhere)
- [Errors](#errors)
- [The time limit](#the-time-limit)
- [Settings](#settings)
- [Nothing is repeated](#nothing-is-repeated)
- [App Check](#app-check)
- [A function at another address](#a-function-at-another-address)
- [The emulator](#the-emulator)
- [Not covered](#not-covered)

## Declare it once, call it anywhere

A function on the server:

```js
exports.joinClub = onCall({ region: "europe-west1" }, async (request) => {
  const place = await join(request.auth?.uid, request.data.clubId);
  if (place > 30) {
    throw new HttpsError("failed-precondition", "The club is full.", { limit: 30 });
  }
  return { place };
});
```

In the app:

```dart
final joinClub = functions.callable<String, int>(
  'joinClub',
  encode: (clubId) => {'clubId': clubId},
  decode: (answer) {
    final json = answer! as Map<String, Object?>;
    return (json['place']! as num).toInt();
  },
);

final result = await joinClub('chess');
```

`encode` and `decode` work with JSON: `null`, `bool`, `num`, `String`, `List`, and `Map` with
`String` keys. Send a `DateTime` as text or as a number. Read a number as `num`: JSON does not tell
`5` from `5.0`, and the platforms answer with different types.

`encode` may also return an object with a `toJson` method, as `jsonEncode` does. When it returns
something else, nothing is sent, and the error says what it was. That includes `double.nan`, which
would end the app on an iPhone. When `decode` throws, the result is a failure too.

Send bytes as base64 text. A `Uint8List` works, but it travels as a list of numbers, which is much
longer.

For a function without a request or an answer, use `void`:

```dart
final leaveAll = functions.callable<void, void>(
  'leaveAllClubs',
  encode: (_) => null,
  decode: (_) {},
);
await leaveAll(null);
```

`callable` returns a `FireCallable`. It can be called like a function, and has the `name` and the
`timeout` of the function. The answer is a `FunctionsResult`, short for `FireResult<T,
FunctionsError>`.

## Errors

```dart
String textOf(FunctionsError error) => switch (error.code) {
  FunctionsErrorCode.unavailable ||
  FunctionsErrorCode.deadlineExceeded => 'You seem to be offline.',
  FunctionsErrorCode.unauthenticated => 'Please sign in again.',
  FunctionsErrorCode.permissionDenied => 'You are not allowed to do that.',
  FunctionsErrorCode.failedPrecondition => switch (error.details) {
    {'limit': final num limit} => 'This club has room for $limit members.',
    _ => 'That is not possible right now.',
  },
  _ => 'Something went wrong. Please try again.',
};
```

`details` is the third argument of the `HttpsError`. Use it, and not `message`, to choose a text:
`message` is not translated, and the web adds the HTTP status to it.

A `FunctionsError` has:

| Property | Tells |
|---|---|
| `code` | What went wrong, for a `switch`. End it with `_`, because later versions can add codes |
| `details` | The third argument of the `HttpsError`, as JSON, or `null` |
| `function` | The name of the function, or its address without the query |
| `message`, `cause`, `stackTrace` | The text, the exception and where it was thrown. For logs only |
| `isUnexpected` | This looks like a bug, see the last column below |

Your function can throw any code but `parse`. These also come from Firebase or from this package:

| Code | Means | `isUnexpected` |
|---|---|---|
| `unavailable` | No answer, mostly because the device is offline | |
| `deadlineExceeded` | No answer within the time limit | |
| `unauthenticated` | Nobody is signed in, the session has ended, or App Check did not accept the app | |
| `permissionDenied` | On phones: Google Cloud does not let everybody call the function | |
| `notFound` | There is no such function in this region | |
| `resourceExhausted` | A quota is used up | |
| `invalidArgument` | `encode` threw, or returned something that JSON does not have. Your function can throw it too | yes |
| `internal` | The function crashed. Its log says why | yes |
| `parse` | `decode` could not read the answer. The function did its work | yes |
| `unknown` | Anything else, and every call on Windows | yes |

`cancelled`, `alreadyExists`, `failedPrecondition`, `aborted` and `outOfRange` come from your
function, and so do `unimplemented` and `dataLoss`, which are unexpected.

Send the unexpected ones to your crash reporting:

```dart
final reporting = WonzyFunctions(
  FirebaseFunctions.instanceFor(region: 'europe-west1'),
  config: FunctionsConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

No message that this package writes has data of the request or the answer in it. A message of your
function or of the SDK is passed on as it is. `cause` is the original exception and can hold
anything.

Three things to know:

- The SDKs have different codes for a device that is offline. This package returns `unavailable` for
  all of them. On the web, a wrong name or region looks the same.
- On phones, a session that has ended makes every call fail with `unauthenticated`, also one to a
  function that needs no user. It begins when the id token runs out, at most an hour later: the SDK
  renews it first, and sends nothing when that fails. Sign the user out, or let them sign in again.
- Two codes are a bad choice for your function. `invalid-argument` counts as a bug of the app, so
  throw `failed-precondition` for what a user typed. And `internal` loses its details on Apple
  platforms, where `unknown` without details arrives as `unavailable`.

## The time limit

A call waits for 60 seconds, which is also how long a function may run by default. Change it in
`FunctionsConfig`, or for one function:

```dart
final createReport = functions.callable<int, String>(
  'createReport',
  encode: (year) => {'year': year},
  decode: (answer) => answer! as String,
  timeout: const Duration(minutes: 5),
);
```

The limit counts everything, also the time to renew the session and the App Check token. The limits
of the SDKs begin after that, and on Apple platforms they only count the time without any data.

The limit ends the waiting and not the function. Set `timeoutSeconds` on the server as well.

## Settings

| Setting of `FunctionsConfig` | Default | What it does |
|---|---|---|
| `timeout` | 60 seconds | How long a call waits, when the function has no limit of its own |
| `onUnexpectedError` | Nothing | Hears of every error with `isUnexpected`. What it throws is ignored |

| Parameter of `callable` | Default | What it does |
|---|---|---|
| `encode`, `decode` | Required | Turn the request into JSON, and the answer into your type |
| `timeout` | The one of the config | The limit of this function |
| `limitedUseAppCheckToken` | `false` | See [App Check](#app-check) |

A limit of zero throws an `ArgumentError`. `callableFromUri` takes the same. Everything else has the
SDK: `functions.nativeFunctions` is its `FirebaseFunctions`, and its calls throw a
`FirebaseFunctionsException`.

## Nothing is repeated

After `unavailable` and `deadlineExceeded` nobody knows whether the function ran. This package does
not try again, because the second call could send a second mail or take the money twice. The HTTP
client below the SDK can still send a request twice when a connection breaks, and users tap twice.

So let a function with side effects recognize a repeated call: send an id that the app makes once
for each action, store it with the result, and answer the same when it comes again. Then it is safe
to call again:

```dart
var order = await placeOrder((id: orderId, item: 'book'));
if (order.errorOrNull?.code == FunctionsErrorCode.unavailable) {
  order = await placeOrder((id: orderId, item: 'book'));
}
```

Nothing is queued offline either. For something that can wait, write a document: Firestore keeps it
until the device is online, and a function can react to it.

## App Check

With App Check in the app, each call carries its token, with no code here. Without a valid token, a
function with `enforceAppCheck` answers `unauthenticated`. That is the same code as for a user who
is not signed in, so check both.

With `consumeAppCheckToken`, the server marks each token as used. It does not refuse a used one by
itself: your function has to read `request.app.alreadyConsumed` and throw. Declare such a function
with `limitedUseAppCheckToken: true`. Every call then gets a new token first, which takes time and
counts against the quota of the provider.

## A function at another address

```dart
final quote = functions.callableFromUri<void, String>(
  Uri.parse('https://api.example.com/quote'),
  encode: (_) => null,
  decode: (answer) => answer! as String,
);
```

For a domain of your own or another project. Functions of the second generation do not need it:
their name and region are enough. The region and the emulator do not count for an address.

The SDK sends the id token of the user and the token of App Check to this address. So use `https`,
write the address into the app, and never take it from a link or a document.

## The emulator

```dart
functions.nativeFunctions.useFunctionsEmulator('localhost', 5001);
```

An iPhone that calls the emulator on your computer fails with `unauthenticated` as soon as there is
a token to send, of a user, App Check or Messaging: the SDK does not send tokens over `http` to
another machine. From `cloud_functions` 7.0.0 on, `allowInsecureTokenAttachment` allows it in debug
builds. The simulator has no such problem.

## Not covered

Functions that stream their answer. In the oldest `cloud_functions` that this package allows, their
errors have no code, and on Android a stream by address loses its request. Use
`functions.nativeFunctions.httpsCallable(name).stream()`, best with 7.2.0 or later.
