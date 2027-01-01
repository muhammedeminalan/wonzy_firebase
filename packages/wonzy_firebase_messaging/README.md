# wonzy_firebase_messaging

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/README.tr.md)

Push messages with Firebase Cloud Messaging, with typed results and no exceptions to catch.

```dart
messaging.watchOpened(Push.fromJson).listen((event) {
  switch (event) {
    case FireSuccess(:final data):
      openChat(data.payload.chatId);
    case FireFailure(:final error):
      print('This message cannot be read: ${error.message}');
  }
});
```

- **Every opened notification, once while the app runs.** The one that started the app and
  every later one come in one stream, also when your app listens late, for example after the
  sign-in.
- **One permission state** that says whether the system can still ask.
- **Typed payloads.** Data that does not fit is a failure in the stream, not a crash.
- **Honest errors.** No token yet on iOS, no key for the web, a topic name that is not
  allowed: each has its own code.

It belongs to
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase)
and works without it. This is an early version: the API can change before 1.0.

**On this page:**
[Quick start](#quick-start) ·
[Ask for the permission](#ask-for-the-permission) ·
[Send the token to your server](#send-the-token-to-your-server) ·
[React to an opened notification](#react-to-an-opened-notification) ·
[Messages while the app is open](#messages-while-the-app-is-open) ·
[Topics](#topics) ·
[More](#more) ·
[Setup](#setup) ·
[What installing it does](#what-installing-it-does) ·
[Settings](#settings) ·
[Errors](#errors) ·
[Limits](#limits)

## Quick start

Your app needs a [Firebase project](https://firebase.google.com/docs/flutter/setup) and the
[setup for each platform](#setup) below. Read [what installing it does](#what-installing-it-does)
too.

```sh
flutter pub add wonzy_firebase_messaging firebase_messaging firebase_core
```

Create one object in `main()`. From then on it keeps the notifications that somebody opens:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';
```

```dart
late final WonzyMessaging messaging;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  messaging = WonzyMessaging(
    FirebaseMessaging.instance,
    config: const MessagingConfig(webVapidKey: 'your public key'),
  );
  runApp(const App());
}
```

`webVapidKey` is only for the web.

## Ask for the permission

Explain first what the notifications are for. The system shows its dialog only once, and on
Android 13 and newer once more after a refusal.

```dart
final result = await messaging.requestPermission();

switch (result.dataOrNull) {
  case MessagingPermission.granted || MessagingPermission.provisional:
    print('Notifications are on.');
  case MessagingPermission.blocked:
    // On Android also after a swipe: asking again shows the dialog.
    print('Turn notifications on here, or in the settings of your device.');
  case MessagingPermission.denied || MessagingPermission.notAsked || null:
    print('You can turn them on later.');
}
```

`getPermission()` reads the state and asks nothing. `isAllowed` is a short way to ask whether a
notification can reach the user:

```dart
final permission = (await messaging.getPermission()).dataOrNull;
if (permission?.isAllowed ?? false) print('Notifications are on.');
```

| `MessagingPermission` | Means | `isAllowed` |
|---|---|---|
| `notAsked` | The user has not been asked. On Android also when another plugin has asked | |
| `granted` | The app may show notifications | yes |
| `provisional` | They arrive quietly, without a question. iOS and macOS only | yes |
| `denied` | Refused. Android 13 and newer may ask once more, older versions never do. Android only | |
| `blocked` | Refused, and only the settings help. On Android also after the dialog was swiped away: asking again shows it | |

What happens after the user has refused:

| Platform | State | `requestPermission()` |
|---|---|---|
| Android 13 and newer, refused once | `denied` | Shows the dialog once more |
| Android 13 and newer, refused twice | `blocked` | Returns at once, without a dialog |
| Android 13 and newer, dialog swiped away without an answer | `blocked` | Shows the dialog again |
| Android 12 and older, turned off in the settings | `denied` | Returns at once. These versions have no dialog |
| iOS and macOS | `blocked` | Returns at once, without a dialog |
| Web | `blocked` | Returns at once, without a dialog |

The SDK cannot tell a dialog that was swiped away from a second refusal. So in the state
`blocked`, keep a button that calls `requestPermission()`, next to the hint about the settings.
Firebase has no call that opens them. On iOS and macOS,
`requestPermission(provisional: true)` does not ask: notifications arrive quietly, and the user
decides on the first one.

## Send the token to your server

The token is the address of the app on one device. It can change, so listen at every start:

```dart
messaging.watchToken().listen((event) {
  switch (event) {
    case FireSuccess(data: final token):
      sendToServer(token);
    case FireFailure(error: MessagingError(code: MessagingErrorCode.apnsTokenMissing)):
      // Normal on iOS right after the start. The token comes later.
      break;
    case FireFailure(:final error):
      print('No token: $error');
  }
});
```

When somebody signs out, remove the token from your server and then call `deleteToken()`:

```dart
final deleted = await messaging.deleteToken();
if (!deleted.isSuccess) print('The old token may still work.');
```

Afterwards the app has no token and no topics. When somebody signs in again, call `getToken()` and
subscribe to the topics again. `getToken()` returns the token once, without a stream. You need it
there and on the web, as below.

**On Apple platforms** Firebase needs an address from Apple first (the APNs token), and Apple
gives it some time after the start. Until then `getToken`, `deleteToken` and the topics fail with
`apnsTokenMissing`, at once. An iOS simulator gets one only with iOS 16 or newer, on a Mac with
Apple silicon or a T2 chip.

**On the web** a token needs the permission and a key. `getToken()` does not ask the user: call
`requestPermission()` in the handler of a tap, then `getToken()`. There are no events for new
tokens.

## React to an opened notification

Write a class for the `data` of your messages. All values are text, also numbers, because that
is all that Firebase sends. A `fromJson` of `json_serializable` works:

```dart
class Push {
  Push.fromJson(Map<String, dynamic> json) : chatId = json['chatId'] as String;

  final String chatId;
}
```

Then use `watchOpened(Push.fromJson)`, as at the top of this page.

- **Listen where the app is ready to go somewhere**, for example in the first page after the
  sign-in. Messages wait until then.
- **There is one listener at a time.** A new one takes the place of the old one, whose stream
  ends. So listen in one place and decide there.
- **Do not call `getInitialMessage()` yourself.** On iOS only the first call has the message, so
  it is missing here then. On Android your app would handle it twice.

`watchOpened` and `watchForeground` have a `FireMessage` for each message:

| Property | What it is |
|---|---|
| `payload` | What your decoder has made of the `data` |
| `title`, `body` | The texts of the notification. `null` when there is none, or when the server has sent the key of a translation |
| `imageUrl` | The address of its image, on every platform |
| `nativeMessage` | The `RemoteMessage` of the SDK, with the id, the time and the rest |

When the decoder throws, the event is a failure with `parse`, and the stream goes on.

## Messages while the app is open

The system shows no notification for a message that arrives while the app is visible. Show
something yourself:

```dart
messaging.watchForeground(Push.fromJson).listen((event) {
  if (event case FireSuccess(:final data)) {
    print('${data.title}: ${data.body}');
  }
});
```

A message that comes while nobody listens is lost, except on Android with `firebase_messaging` 17.1 or
newer: there the next listener gets those of the last 60 seconds, 50 at most. On the web, messages come
after a successful `getToken()` in the same session.

On iOS and macOS the system can show it as well:

```dart
await messaging.nativeMessaging.setForegroundNotificationPresentationOptions(
  alert: true,
  badge: true,
  sound: true,
);
```

On Android that needs another package, such as
[`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications). A tap on
what that package shows does not reach `watchOpened`.

## Topics

```dart
final result = await messaging.subscribeToTopic('news');
if (result case FireFailure(:final error)) {
  print('Not subscribed: $error');
}
```

```dart
final ended = await messaging.unsubscribeFromTopic('news');
if (ended.isSuccess) print('No more news.');
```

Both need the network. After `timeout` and `unavailable` the SDK tries again by itself, so it can
still happen later. `unsubscribeFromTopic` also works for a topic that the device does not have.

A name has 1 to 900 letters, digits or the characters `-_.~%`. Anything else fails with
`invalidTopic` before the call. Everybody can subscribe to every topic, so do not send private
messages to one. A device can have 2000 topics, and nothing can list them.

Topics do not exist on the web. [Your server can
subscribe](https://firebase.google.com/docs/cloud-messaging/manage-topic-subscriptions) a token.

## More

- [Badge and images](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/badge-and-images.md):
  what the payload needs, and the steps in Xcode.
- [Messages in the background](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/background-handler.md):
  the function that your app has to write.

## Setup

The [Firebase guide](https://firebase.google.com/docs/cloud-messaging/flutter/get-started) has
all steps with pictures. In short:

| Platform | What it needs |
|---|---|
| iOS, macOS | [Method swizzling](https://firebase.google.com/docs/cloud-messaging/flutter/get-started), which is on by default: do not set `FirebaseAppDelegateProxyEnabled` to `NO` in `Info.plist`. In Xcode, the capabilities **Push Notifications** and, on iOS, **Background Modes** with *Background fetch* and *Remote notifications*. In the Firebase console, an [APNs key](https://firebase.google.com/docs/cloud-messaging/flutter/get-started) under Settings > General > Cloud Messaging |
| Android | Android 7 or newer, with Google Play services |
| Web | A key under Settings > General > Cloud Messaging > Web Push certificates for `webVapidKey`, and the service worker [`web/firebase-messaging-sw.js`](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages) |
| Windows, Linux | Not available. Every call fails with `unsupportedPlatform`, `watchToken` has that failure as its only event, and no messages come |

## What installing it does

The package adds `firebase_messaging` to your app. That acts before you call anything:

- **It registers the app at the start.** As soon as Firebase is initialized, the SDK creates a
  token and sends data about the app and the device to Firebase. On iOS it also registers with
  Apple.
- **Android:** the app gets the permissions `POST_NOTIFICATIONS`, `WAKE_LOCK`,
  `com.google.android.c2dm.permission.RECEIVE` and the two for the network, and 9 more components in
  its manifest.
- **iOS:** the plugin can take over the delegate of the notification center. Other code that sets
  `UNUserNotificationCenter.delegate` can be affected.
- **Size:** about 0.3 MB in an Android app and 0.6 MB in an iOS app that has `firebase_core`
  already.

To wait for the consent of the user, switch the start off. In `ios/Runner/Info.plist`:

```xml
<key>FirebaseMessagingAutoInitEnabled</key>
<false/>
```

In `android/app/src/main/AndroidManifest.xml`, inside of `<application>`:

```xml
<meta-data
    android:name="firebase_messaging_auto_init_enabled"
    android:value="false" />
```

Do not call `watchToken()` or `getToken()` before the user agrees: on Android they create a token all
the same. On iOS and macOS they fail with `apnsTokenMissing` until then. Switch it on when the user
agrees. The device remembers it:

```dart
await messaging.nativeMessaging.setAutoInitEnabled(true);
```

If your app has Firebase Analytics, switch that off in the same way: the
[Firebase guide](https://firebase.google.com/docs/cloud-messaging/flutter/get-started) says how.

## Settings

```dart
final withSettings = WonzyMessaging(
  FirebaseMessaging.instance,
  config: MessagingConfig(
    timeout: const Duration(seconds: 30),
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

| Setting of `MessagingConfig` | Default | What it does |
|---|---|---|
| `timeout` | 15 seconds | How long a call waits. Asking for the permission has no limit |
| `webVapidKey` | Nothing | The public key for the web. Without it, `getToken` fails there with `misconfigured` |
| `onUnexpectedError` | Nothing | Hears of every error with `isUnexpected`, and of an error in a stream once for each listener |

`messaging.nativeMessaging` is the `FirebaseMessaging` of the SDK, for what is not covered here. Its
calls throw a `FirebaseException`. A `timeout` of zero throws an `ArgumentError`.

## Errors

Every call returns a `MessagingResult`, short for `FireResult<T, MessagingError>`. None of them
throws. The `MessagingError` has a `code`, and for your logs `message`, `cause` and `stackTrace`:

| Code | Means | `isUnexpected` |
|---|---|---|
| `apnsTokenMissing` | Apple has not given this device an address yet. Normal in the first seconds. It stays without the capability "Push Notifications", and while the automatic start is off | |
| `permissionDenied` | The web gives no token without the permission | |
| `unavailable` | The server cannot be reached, or asks to slow down | |
| `timeout` | No answer in time. The SDK can still finish its work later | |
| `unsupportedPlatform` | There are no push messages here, or no topics, as on the web | |
| `invalidTopic` | The name of the topic is not allowed. Nothing was sent | yes |
| `parse` | Your decoder could not read the message. `cause` can hold a part of it | yes |
| `misconfigured` | Something is missing in the console or in the app. `message` says what | yes |
| `unknown` | Anything else | yes |

Send the unexpected ones to a crash reporting service, as above.

On iOS and the web, a missing network often has no code of its own. It is `unknown` then, with the
text of the system, and counts as unexpected.

## Limits

- **Tokens, not installation ids.** Firebase is
  [replacing tokens](https://firebase.google.com/docs/cloud-messaging/migrate/tokens-to-fids) with
  Firebase installation ids. This package still uses tokens, as they work with every version of
  `firebase_messaging` that it supports. An app that turns on installation ids gets `misconfigured`
  from `getToken()`. Use `nativeMessaging.register()` there.
- **Android can repeat the message that started the app.** Firebase keeps it on the device. When
  Android stops the app and the user comes back from the list of recent apps, it would come
  again. This package makes Firebase delete it, but the app can be stopped before that. If a
  second time would hurt, remember the id in the storage of your app:

  ```dart
  Future<void> openOnce(FireMessage<Push> message) async {
    final id = message.nativeMessage.messageId;
    if (id != null && id == await loadLastOpenedId()) return;
    if (id != null) await saveLastOpenedId(id);
    openChat(message.payload.chatId);
  }
  ```

- **iOS after a reinstall.** When the dialog of the old installation was still open,
  `requestPermission()` can return `notAsked` although the user has just answered.
  `getPermission()` is right a moment later. Seen on a simulator.
- **The web has no opened messages.** The browser opens the
  [link of the message](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages),
  or your service worker decides.
- **iOS with `firebase_messaging` 16:** a tap is lost if the same message had already started the
  app in the background (`content-available`). Version 17 has fixed that.
- **No local notifications**, no channels and no scheduling.
- **Not tested with a real push yet.** Opened messages were tested on an iOS 27 simulator with
  simulated pushes, both for a start of the app and for an app in the background. Android and the
  web were only tested in Dart. A token from Firebase was not requested.

## Türkçe

Firebase Cloud Messaging ile push mesajları: tipli sonuçlar, tek bir izin durumu ve uygulamayı açan her
bildirim için, geç dinlemeye başlasanız bile çalışan tek bir stream. Bu erken bir sürüm: API 1.0'dan önce
değişebilir.

**SDK, siz hiçbir çağrı yapmadan, Firebase başlar başlamaz bir token oluşturur ve cihaz bilgisi gönderir.**
Bunu nasıl kapatacağınız da Türkçe sayfada.

Bu bölüm kısa bir özet.
**[Türkçe sayfanın tamamı](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/README.tr.md)**
izinleri, token'ları, topic'leri, platform kurulumunu ve paketi eklemenin ne yaptığını anlatıyor.

Paketi ekleyin. Uygulamanızın ayrıca bir
[Firebase projesine](https://firebase.google.com/docs/flutter/setup) ve her platform için kuruluma
ihtiyacı var:

```sh
flutter pub add wonzy_firebase_messaging firebase_messaging firebase_core
```

`main()` içinde tek bir nesne oluşturun. O andan itibaren birinin açtığı bildirimleri saklar:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:wonzy_firebase_messaging/wonzy_firebase_messaging.dart';
```

```dart
late final WonzyMessaging messaging;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  messaging = WonzyMessaging(
    FirebaseMessaging.instance,
    config: const MessagingConfig(webVapidKey: 'your public key'),
  );
  runApp(const App());
}
```

Uygulamanın bir yere gitmeye hazır olduğu noktada, örneğin girişten sonra dinleyin:

```dart
messaging.watchOpened(Push.fromJson).listen((event) {
  switch (event) {
    case FireSuccess(:final data):
      openChat(data.payload.chatId);
    case FireFailure(:final error):
      print('This message cannot be read: ${error.message}');
  }
});
```

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated
with or endorsed by Google.
