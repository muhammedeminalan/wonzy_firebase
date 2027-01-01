# Rozet ve görseller

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/badge-and-images.md) | **Türkçe**

Firebase ikisini de Flutter'da native kod olmadan yapabilir: mesaj ne istediğini söyler. Yalnızca iOS'taki görseller
uygulamanızda bir şey gerektirir ve bunu sizin yerinize hiçbir paket kuramaz.

Örnekler, sunucunuzun [FCM HTTP API'sine](https://firebase.google.com/docs/reference/fcm/rest/v1/projects.messages)
yaptığı bir isteğin gövdesidir.

## Rozet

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

- **iOS ve macOS:** `badge`, simgenin üzerindeki sayıdır, eklenecek bir sayı değil. Onu sunucunuzun bilmesi gerekir.
  `0` rozeti kaldırır.
- **Android:** launcher karar verir. Çoğu, bildirimi olan uygulamada bir nokta gösterir, bazıları
  `notification_count` toplamını. Bildirimlerle birlikte kaybolur.
- **Web:** mesajda rozet yoktur.

iOS'taki rozet bir şey onu değiştirene kadar kalır. Uygulama açıldığında kaldırmak için yalnızca bunu yapan bir paket
kullanın, örneğin [`app_badge_plus`](https://pub.dev/packages/app_badge_plus):

```sh
flutter pub add app_badge_plus
```

Sonra `AppBadgePlus.updateBadge(0)` çağırın.

## Görseller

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

- Adres herkese açık olmalı ve `https` kullanmalıdır. Android'de görsel en fazla 1 MB olabilir.
- **Android**, uygulama arka plandayken başka bir şeye gerek olmadan gösterir.
- **Web:** Chrome bazı sistemlerde gösterir. Diğer tarayıcılar yok sayar.
- **iOS** aşağıdaki extension'ı ister. O olmadan mesaj görselsiz gelir.
- Uygulama açıkken `FireMessage.imageUrl` her platformda adresi içerir.

### iOS için extension

iOS, `mutable-content` içeren her mesajı göstermeden önce uygulamanızın küçük bir programına, Notification Service
Extension'a verir. Görseli o program yükler. Onu bir kez eklersiniz.

1. `ios/Runner.xcworkspace`'i Xcode'da açın.
2. **File > New > Target…**, sonra **Notification Service Extension**, sonra **Next** seçin.
3. Ürün adı olarak `ImageNotification` yazın, **Swift**'i ve ekibinizi seçin, **Finish**'e basın. Xcode scheme'i
   sorduğunda **Don't Activate**'e basın.
4. **Runner** projesini, sonra **ImageNotification** target'ını, sonra **General**'ı seçin. **Minimum Deployments**'ı
   **Runner** target'ının sürümüne ayarlayın. Xcode burada en yeni iOS'u alır ve eski cihazlar o zaman extension'ı
   yok sayar.
5. Firebase SDK'sını extension'a, uygulamanızın plugin'lerini aldığı yolla ekleyin:
   - **Swift Package Manager**, Flutter 3.44 ve üstünün varsayılanı: **File > Add Package Dependencies…** seçin ve
     `https://github.com/firebase/firebase-ios-sdk` yazın. **Dependency Rule** olarak **Up to Next Major Version**'ı ve
     Xcode'un solda **Package Dependencies** altında zaten listelediği `firebase-ios-sdk` sürümünü alın: bir uygulamada
     yalnızca bir tane olabilir. **Add Package**'a basın. **FirebaseMessaging** ürünü için **ImageNotification**
     target'ını, diğer hepsi için **None**'ı seçin.
   - **CocoaPods**: bunu `ios/Podfile`'ın sonuna ekleyin ve `ios` içinde `pod install` çalıştırın:

     ```ruby
     target 'ImageNotification' do
       use_frameworks!
       pod 'Firebase/Messaging'
     end
     ```

6. `ios/ImageNotification/NotificationService.swift` içindeki her şeyi silip yerine şunu koyun:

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

7. **Runner** target'ını, sonra **Build Phases**'i seçin. **Embed Foundation Extensions**'ı **Thin Binary**'nin üstüne
   sürükleyin. Yoksa build "Cycle inside Runner" ile hata verir.
8. Uygulamayı bir cihazda çalıştırın ve ona bir mesaj gönderin.

Firebase rehberinde [aynı adımlar](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages)
kendi Swift dosyasıyla var.

Görsel görünmüyorsa sırayla şunları kontrol edin: `mutable-content` `1` sayısıdır, adres `.jpg`, `.png` ya da `.gif`
ile biter, bir tarayıcıda giriş yapmadan açılır ve 4. adımdaki sürüm cihazdakinden yeni değildir.

### Ne test edildi?

Flutter 3.50, Swift Package Manager ve Firebase iOS SDK 13.3.0 ile, bu extension'ı içeren bir uygulama iOS
simülatörü için derleniyor ve 7. adım olmadan build hata veriyor. Adımları, Xcode projesini aynı şekilde
değiştiren bir script yaptı. **Test edilmeyenler:** gerçek cihazda bildirim içindeki görsel (simülatör bunu
gösteremez), CocoaPods ile kurulum ve gerçek cihazda rozet.
