# Change values without an update

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/remote-config.tr.md)

```dart
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:wonzy_firebase/remote_config.dart';
```

```dart
final config = WonzyRemoteConfig(FirebaseRemoteConfig.instance);
```

Create one of these and share it. `remote_config.dart` is an import of its own, so an app without it
has less code. The plugin `firebase_remote_config` is still a dependency of every app that uses this
package.

Everybody who has the app can read all values. Never put a key or a password there.

- [Declare each parameter once](#declare-each-parameter-once)
- [Read a value](#read-a-value)
- [A wrong value in the console](#a-wrong-value-in-the-console)
- [Get new values](#get-new-values)
- [Settings](#settings)
- [Live updates](#live-updates)
- [Platforms](#platforms)

## Declare each parameter once

```dart
enum AppTheme { light, dark }

final class Banner {
  const Banner({required this.title, required this.link});

  factory Banner.fromJson(Map<String, Object?> json) => Banner(
    title: json['title']! as String,
    link: Uri.parse(json['link']! as String),
  );

  final String title;
  final Uri link;
}

abstract final class Parameters {
  static const isChatOpen = RemoteBool('is_chat_open', defaultValue: false);
  static const maxMembers = RemoteInt('max_members', defaultValue: 30);
  static const fee = RemoteDouble('fee', defaultValue: 0.05);
  static const welcome = RemoteString('welcome', defaultValue: 'Hello');
  static const theme = RemoteEnum<AppTheme>(
    'theme',
    values: AppTheme.values,
    defaultValue: AppTheme.light,
  );
  static const banner = RemoteJson<Banner?>(
    'banner',
    decode: Banner.fromJson,
    defaultValue: null,
  );
}
```

Each of them is a `RemoteParameter`, with a `name` and a `defaultValue`.

The default is in the code only, so there is no `setDefaults` to keep in step. The name of an enum
value is the text in the console.

## Read a value

```dart
final limit = config.value(Parameters.maxMembers);
```

`value` never waits and never throws, so a build method can call it. It returns the last value that the
app fetched and made active. The device keeps that one, so it is there at the next start and offline.

You get the default

- before the first `refresh` that succeeds on this device,
- when the console has no value, or says "Use in-app default",
- when the value in the console has the wrong type,
- on the web also after each start, until the first `refresh` is done, whether it works or not.

## A wrong value in the console

Somebody writes `many` where the app reads a number. The app does not crash, and it does not get `0` as
with the SDK. It gets the default, and you get an error, once for each wrong value after each start of
the app:

```dart
final reporting = WonzyRemoteConfig(
  FirebaseRemoteConfig.instance,
  options: RemoteConfigOptions(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

`error.code` is `invalidValue`, and `error.parameter` is the name. Without this listener, nobody hears
of it.

What fits:

| Parameter | Fits |
|---|---|
| `RemoteBool` | `true` and `false` in any case, `1` and `0` |
| `RemoteInt` | A whole number, also as `5.0` or `1e3`. `2.5` does not fit |
| `RemoteDouble` | Any number, but not `NaN` or `Infinity` |
| `RemoteString` | Everything |
| `RemoteEnum` | The name of one of the values, in the same case |
| `RemoteJson` | An object that `decode` accepts without throwing |

An app that was published before you added an enum value does not know it. Give a new value to new
versions only, with a condition on the version in the console.

## Get new values

```dart
final result = await config.refresh();
switch (result) {
  case FireSuccess(data: final isNew):
    if (isNew) showNewValues();
  case FireFailure():
    // The app goes on with the values that it has.
    break;
}
```

Call it when the app starts. It fetches the values and makes them active. An app that waits for it
waits for 15 seconds at most, which you can change with `RemoteConfigOptions.timeout`. An app that does
not wait shows the old values first, and the new ones at the next build.

`refresh` does not ask the server each time. While the last values are younger than
`minimumFetchInterval`, 12 hours by default, it succeeds with them. So a change in the console needs up
to 12 hours and a refresh to arrive, unless you use live updates. Shorten it while you develop:

```dart
final debugConfig = WonzyRemoteConfig(
  FirebaseRemoteConfig.instance,
  options: const RemoteConfigOptions(minimumFetchInterval: Duration.zero),
);
```

Do not publish an app like that. The server then refuses devices that ask too often, and the SDK makes
a pause that gets longer each time, up to some hours. On Android it goes on after a restart of the app.

| Code | Means | `isUnexpected` |
|---|---|---|
| `unavailable` | No answer, mostly because the device is offline. On Windows every failure | |
| `timeout` | No answer within the time limit | |
| `tooManyRequests` | The SDK makes a pause | |
| `serverError` | The server answered with an error | |
| `cancelled` | Another fetch got in the way. iPhones and Macs only | |
| `permissionDenied` | The Remote Config API is off in Google Cloud. `serverError` on the web | yes |
| `invalidValue` | A value has the wrong type. Only `onUnexpectedError` gets it | yes |
| `updatesUnavailable` | Live updates do not work now. Only `watchUpdates` has it | |
| `unsupportedPlatform` | No live updates on this platform. Only `watchUpdates` has it | |
| `unknown` | Anything else | yes |

The SDKs are not equally good at telling these apart:

- When `unavailable` never goes away on a device that is online, read `error.message`. The phones use
  the same code when they cannot register the app, for example with a wrong API key.
- `tooManyRequests` does not always mean that your app asked too often. The SDK makes the same pause
  when the server has trouble of its own. On the web a refresh waits during the pause, so this comes
  only at the end of the time limit.
- On iPhones and Macs the SDK runs only one fetch at a time. A `refresh` during the one of a live
  update fails with `cancelled` when the values are older than `minimumFetchInterval`, and the first
  `refresh` ends the other one too. That is why the first `refresh` comes before `watchUpdates`.

`refresh` returns a `RemoteConfigResult`, short for `FireResult<T, RemoteConfigError>`. The error has
the `code`, a `RemoteConfigErrorCode`, the `parameter` when it is about one, `isUnexpected`, and for
your logs `message`, `cause` and `stackTrace`. They can hold a part of the value.

## Settings

| Setting of `RemoteConfigOptions` | Default | What it does |
|---|---|---|
| `timeout` | 15 seconds | How long `refresh` waits. At least one second |
| `minimumFetchInterval` | 12 hours | How old the values may be before `refresh` asks the server again |
| `onUnexpectedError` | Nothing | Hears of every error with `isUnexpected`, and is the only way to hear of a wrong value |

Numbers that cannot work throw an `ArgumentError`. `config.nativeRemoteConfig` is the
`FirebaseRemoteConfig` of the SDK, for example for custom signals. Its `setDefaults` has no effect on
`value`.

## Live updates

Listen after the first `refresh`:

```dart
final updates = config.watchUpdates().listen((event) {
  switch (event) {
    case FireSuccess(data: final names):
      if (names.contains(Parameters.theme.name)) showNewValues();
    case FireFailure(:final error):
      log('Live updates: $error');
  }
});
```

An event comes some seconds after somebody publishes in the console. It has the names of the parameters
that changed, and `config.value` has the new values already. Live updates do not wait for
`minimumFetchInterval`.

What you can rely on, and what not:

- There is a connection while somebody listens and the app is in the foreground. An app that comes back
  hears of a change then. Cancel the subscription to close it. On the web it stays open until the page
  is closed.
- A failure is an event, and the stream goes on. But in general only the web has one. On Android,
  iPhones and Macs the plugin loses the errors of the SDK, so nothing tells that live updates do not
  work. Call `refresh` at each start as well.
- On the web, no event comes before the first successful `refresh`.
- On Windows, the only event is a failure with `unsupportedPlatform`, and the stream ends.
- New values are active at once, also in the middle of something. Keep a value in a variable when it
  must not change while the user does something.

## Platforms

Android, iOS, macOS, the web and Windows. macOS needs the capability "Keychain Sharing", or each fetch
fails. Firebase has no plugin for Linux: `Firebase.initializeApp` already fails there.

There is no emulator for Remote Config. In a test, use the defaults, or read the values through a class
of your own that the test can replace. The `clock` of `WonzyRemoteConfig` only says how old the last
fetch is.
