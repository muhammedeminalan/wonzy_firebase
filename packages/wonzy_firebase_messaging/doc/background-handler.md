# Messages in the background

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/background-handler.tr.md)

Most apps do not need this. A message with a `notification` is shown by the system, and
`watchOpened` has it after a tap. Write a handler only to work with a message while the app is not
visible, for example to store something.

This package does not wrap the handler. Android starts it without the rest of your app, in an
isolate of its own. So it has to be a function that the system can find by its name.

```dart
@pragma('vm:entry-point')
Future<void> onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print('Got ${message.messageId} in the background.');
}
```

Register it in `main()`, before `runApp()`:

```dart
FirebaseMessaging.onBackgroundMessage(onBackgroundMessage);
```

The rules of the
[Firebase guide](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages):

- **A top-level function**, not a method and not a function without a name.
- **With `@pragma('vm:entry-point')`** right above it. Without that, a release build can remove it.
- **No state of your app.** On Android, global variables have their first value and there is no
  user interface. Use storage to hand something over. Initialize other Firebase products first.
- **Be quick.** The system can stop a handler that takes longer than about 30 seconds.

Do not create a `WonzyMessaging` in the handler. It is for the part of the app that the user sees.

## When it runs

| Platform | |
|---|---|
| Android | For every message, with or without a `notification`. Not after the user has force-stopped the app in the settings |
| iOS | Only with `"content-available": 1` in `apns.payload.aps`, and the background mode *Remote notifications*. Apple decides when, and does not run it after the user has swiped the app away |
| macOS | While the app runs and is not in front |
| Web | Never. Use `onBackgroundMessage` in `web/firebase-messaging-sw.js` |

A message without a `notification` has a low priority. To wake a device, set `"priority": "high"`
for Android, and for Apple the headers `"apns-push-type": "background"` and `"apns-priority": "5"`.
The system can still hold it back to save the battery.
