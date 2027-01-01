# Arka planda mesajlar

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/background-handler.md) | **Türkçe**

Çoğu uygulamanın buna ihtiyacı yoktur. `notification` içeren bir mesajı sistem gösterir; kullanıcı ona
dokununca mesaj `watchOpened`'a gelir. Yalnızca uygulama görünür değilken bir mesajla iş yapmak için handler
yazın, örneğin bir şey saklamak için.

Bu paket handler'ı sarmaz. Android onu uygulamanızın geri kalanı olmadan, kendi isolate'inde başlatır. Bu yüzden
sistemin adıyla bulabileceği bir fonksiyon olmalıdır.

```dart
@pragma('vm:entry-point')
Future<void> onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print('Got ${message.messageId} in the background.');
}
```

Onu `main()` içinde, `runApp()`'ten önce kaydedin:

```dart
FirebaseMessaging.onBackgroundMessage(onBackgroundMessage);
```

[Firebase rehberinin](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages)
kuralları:

- **Top-level bir fonksiyon**, metot ya da anonim fonksiyon değil.
- Hemen üstünde **`@pragma('vm:entry-point')`**. O olmadan release build onu kaldırabilir.
- **Uygulamanızın state'ine erişemezsiniz.** Android'de global değişkenler ilk değerlerindedir ve kullanıcı
  arayüzü yoktur. Bir şey aktarmak için depolama kullanın. Diğer Firebase ürünlerini önce başlatın.
- **Hızlı olun.** Sistem, yaklaşık 30 saniyeden uzun süren bir handler'ı durdurabilir.

Handler içinde `WonzyMessaging` oluşturmayın. O, uygulamanın kullanıcının gördüğü kısmı içindir.

## Ne zaman çalışır?

| Platform | |
|---|---|
| Android | `notification` içersin içermesin her mesaj için. Kullanıcı uygulamayı ayarlardan zorla durdurduktan sonra çalışmaz |
| iOS | Yalnızca `apns.payload.aps` içinde `"content-available": 1` ve *Remote notifications* arka plan modu ile. Zamanına Apple karar verir ve kullanıcı uygulamayı kaydırıp kapattıktan sonra çalıştırmaz |
| macOS | Uygulama çalışıyor ama önde değilken |
| Web | Asla. `web/firebase-messaging-sw.js` içinde `onBackgroundMessage` kullanın |

`notification` içermeyen bir mesajın önceliği düşüktür. Bir cihazı uyandırmak için Android'de
`"priority": "high"`, Apple için `"apns-push-type": "background"` ve `"apns-priority": "5"` header'larını ayarlayın.
Sistem pili korumak için onu yine de bekletebilir.
