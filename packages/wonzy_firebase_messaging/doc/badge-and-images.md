# Badge and images

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/badge-and-images.tr.md)

Firebase can do both without native code in Flutter: the message says what it wants. Only images
on iOS need something in your app, and no package can install that for you.

The examples are the body of a request of your server to the
[FCM HTTP API](https://firebase.google.com/docs/reference/fcm/rest/v1/projects.messages).

## Badge

```json
{
  "message": {
    "token": "the token of the device",
    "notification": { "title": "New message", "body": "Hello" },
    "apns": { "payload": { "aps": { "badge": 3 } } },
    "android": { "notification": { "notification_count": 3 } }
  }
}
```

- **iOS and macOS:** `badge` is the number on the icon, not a number to add. Your server has to
  know it. `0` removes the badge.
- **Android:** the launcher decides. Most show a dot for an app that has notifications, and some
  show the sum of `notification_count`. It goes away with the notifications.
- **Web:** there is no badge in the message.

The badge on iOS stays until something changes it. To remove it when the app opens, use a package
that does only that, such as [`app_badge_plus`](https://pub.dev/packages/app_badge_plus):

```sh
flutter pub add app_badge_plus
```

Then call `AppBadgePlus.updateBadge(0)`.

## Images

```json
{
  "message": {
    "token": "the token of the device",
    "notification": { "title": "New photo", "body": "From the trip" },
    "android": { "notification": { "image": "https://example.com/photo.png" } },
    "apns": {
      "payload": { "aps": { "mutable-content": 1 } },
      "fcm_options": { "image": "https://example.com/photo.png" }
    },
    "webpush": { "notification": { "image": "https://example.com/photo.png" } }
  }
}
```

- The address has to be public and use `https`. On Android the image can have 1 MB at most.
- **Android** shows it without anything else, when the app is in the background.
- **Web:** Chrome shows it on some systems. Other browsers ignore it.
- **iOS** needs the extension below. Without it, the message arrives without the image.
- While the app is open, `FireMessage.imageUrl` has the address on every platform.

### The extension for iOS

iOS hands each message with `mutable-content` to a small program of your app, the Notification
Service Extension, before it shows it. That program loads the image. You add it once.

1. Open `ios/Runner.xcworkspace` in Xcode.
2. Choose **File > New > Target…**, then **Notification Service Extension**, then **Next**.
3. Type the product name `ImageNotification`, choose **Swift** and your team, and press **Finish**.
   Press **Don't Activate** when Xcode asks about the scheme.
4. Select the project **Runner**, then the target **ImageNotification**, then **General**. Set
   **Minimum Deployments** to the version of the target **Runner**. Xcode takes the newest iOS
   here, and older devices would then ignore the extension.
5. Add the Firebase SDK to the extension, in the way your app gets its plugins:
   - **Swift Package Manager**, the default of Flutter 3.44 and newer: choose **File > Add Package
     Dependencies…** and type `https://github.com/firebase/firebase-ios-sdk`. As **Dependency
     Rule**, take **Up to Next Major Version** and the version of `firebase-ios-sdk` that Xcode
     already lists under **Package Dependencies** on the left: an app can only have one. Press **Add
     Package**. Choose the target **ImageNotification** for the product **FirebaseMessaging**, and
     **None** for all others.
   - **CocoaPods**: add this at the end of `ios/Podfile`, and run `pod install` in `ios`:

     ```ruby
     target 'ImageNotification' do
       use_frameworks!
       pod 'Firebase/Messaging'
     end
     ```

6. Replace everything in `ios/ImageNotification/NotificationService.swift`:

   ```swift
   import FirebaseMessaging
   import UserNotifications

   final class NotificationService: UNNotificationServiceExtension {
     private var show: ((UNNotificationContent) -> Void)?
     private var content: UNMutableNotificationContent?

     override func didReceive(
       _ request: UNNotificationRequest,
       withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
     ) {
       guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else {
         contentHandler(request.content)
         return
       }
       show = contentHandler
       self.content = content
       // Loads the image of the message and adds it. Without one, it shows the message at once.
       Messaging.serviceExtension()
         .populateNotificationContent(content, withContentHandler: contentHandler)
     }

     // The image took too long, about 30 seconds: show the message without it.
     override func serviceExtensionTimeWillExpire() {
       if let show, let content { show(content) }
     }
   }
   ```

7. Select the target **Runner**, then **Build Phases**. Drag **Embed Foundation Extensions** above
   **Thin Binary**. Otherwise the build fails with "Cycle inside Runner".
8. Run the app on a device and send a message to it.

The Firebase guide has the
[same steps](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages) with its
own Swift file.

If the image does not appear, check in this order: `mutable-content` is the number `1`, the
address ends in `.jpg`, `.png` or `.gif`, it opens in a browser without a sign-in, and the version
of step 4 is not newer than the device.

### What was tested

With Flutter 3.50, Swift Package Manager and Firebase iOS SDK 13.3.0, an app with this extension
builds for the iOS simulator, and the build fails without step 7. The steps were done by a script
that changes the Xcode project in the same way. **Not tested:** an image in a notification on a
device, which the simulator cannot show, the way with CocoaPods, and a badge on a device.
