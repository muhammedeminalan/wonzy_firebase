# wonzy_firebase_messaging

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/README.md) | **Türkçe**

Firebase Cloud Messaging ile push mesajları: tipli sonuçlar, yakalamanız gereken exception yok.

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

- **Açılan her bildirim, uygulama çalıştığı sürece bir kez.** Uygulamayı başlatan bildirim de sonradan
  açılanlar da tek bir stream'den gelir. Uygulamanız geç, örneğin girişten sonra dinlemeye başlasa bile
  bildirim kaybolmaz.
- **Tek bir izin durumu.** Sistemin hâlâ sorup soramayacağını söyler.
- **Tipli payload.** Uymayan veri stream'de bir hata olur, uygulamayı çökertmez.
- **Anlaşılır hatalar.** iOS'ta token henüz yok, web için anahtar yok, topic adı geçersiz: her birinin
  kendi kodu var.

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
ailesinin parçasıdır ve onsuz da çalışır. Bu erken bir sürüm: API 1.0'dan önce değişebilir.

## Hızlı başlangıç

Uygulamanızın bir [Firebase projesine](https://firebase.google.com/docs/flutter/setup) ve aşağıdaki
[platform kurulumuna](#kurulum) ihtiyacı var. [Paketi eklemenin ne yaptığını](#paketi-eklemek-ne-yapar)
da okuyun.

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

`webVapidKey` yalnızca web içindir.

## İzin isteme

Önce bildirimlerin ne işe yaradığını anlatın. Sistem kendi penceresini yalnızca bir kez gösterir, Android 13
ve üstünde bir retten sonra bir kez daha.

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

`getPermission()` durumu okur ve hiçbir şey sormaz. Kullanıcı reddettikten sonra ne olur:

| Platform | Durum | `requestPermission()` |
|---|---|---|
| Android 13 ve üstü, bir kez reddedildi | `denied` | Pencereyi bir kez daha gösterir |
| Android 13 ve üstü, iki kez reddedildi | `blocked` | Pencere göstermeden hemen döner |
| Android 13 ve üstü, pencere cevap verilmeden kaydırılıp kapatıldı | `blocked` | Pencereyi tekrar gösterir |
| Android 12 ve altı, ayarlardan kapatıldı | `denied` | Hemen döner. Bu sürümlerde pencere yoktur |
| iOS ve macOS | `blocked` | Pencere göstermeden hemen döner |
| Web | `blocked` | Pencere göstermeden hemen döner |

SDK, kaydırılıp kapatılan bir pencereyi ikinci bir retten ayıramaz. Bu yüzden `blocked` durumunda,
ayarlarla ilgili ipucunun yanında `requestPermission()` çağıran bir buton da tutun. Firebase'de ayarları
açan bir çağrı yoktur. iOS ve macOS'ta `requestPermission(provisional: true)` soru sormaz: bildirimler
sessizce gelir, kullanıcı ilk bildirimde karar verir.

## Token'ı sunucunuza gönderme

Token, uygulamanın bir cihazdaki adresidir. Değişebilir, bu yüzden her açılışta dinleyin:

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

Kullanıcı çıkış yaptığında token'ı sunucunuzdan silin, ardından `deleteToken()` çağırın.

**Apple platformlarında** Firebase'in önce Apple'dan bir adres (APNs token) alması gerekir ve Apple bunu
açılıştan bir süre sonra verir. O zamana kadar `getToken`, `deleteToken` ve topic çağrıları hemen
`apnsTokenMissing` ile hata verir. Bir iOS simülatörü bu adresi yalnızca iOS 16 veya üstünde, Apple silicon
ya da T2 çipli bir Mac'te alır.

**Web'de** token için hem izin hem de anahtar gerekir. `getToken()` kullanıcıya sormaz: bir dokunmanın
handler'ında önce `requestPermission()`, sonra `getToken()` çağırın. Yeni token'lar için event gelmez.

## Açılan bir bildirime tepki verme

Mesajlarınızın `data` kısmı için bir sınıf yazın. Bütün değerler metindir, sayılar da, çünkü Firebase
yalnızca metin gönderir. `json_serializable`'ın `fromJson`'ı da olur:

```dart
class Push {
  Push.fromJson(Map<String, dynamic> json) : chatId = json['chatId'] as String;

  final String chatId;
}
```

Sonra bu sayfanın başındaki gibi `watchOpened(Push.fromJson)` kullanın.

- **Uygulamanın bir yere gitmeye hazır olduğu noktada dinleyin**, örneğin girişten sonraki ilk sayfada.
  Mesajlar o zamana kadar bekler.
- **Aynı anda tek bir dinleyici olur.** Yenisi eskisinin yerini alır ve eskisinin stream'i biter. Bu
  yüzden tek bir yerde dinleyin ve kararı orada verin.
- **`getInitialMessage()`'ı kendiniz çağırmayın.** iOS'ta mesajı yalnızca ilk çağrı alır; siz çağırırsanız
  mesaj `watchOpened`'a gelmez. Android'de ise uygulamanız onu iki kez işler.

## Uygulama açıkken gelen mesajlar

Uygulama görünürken gelen bir mesaj için sistem bildirim göstermez. Kendiniz bir şey gösterin:

```dart
messaging.watchForeground(Push.fromJson).listen((event) {
  if (event case FireSuccess(:final data)) {
    print('${data.title}: ${data.body}');
  }
});
```

iOS ve macOS'ta sistem de gösterebilir:

```dart
await messaging.nativeMessaging.setForegroundNotificationPresentationOptions(
  alert: true,
  badge: true,
  sound: true,
);
```

Android'de bunun için başka bir paket gerekir, örneğin
[`flutter_local_notifications`](https://pub.dev/packages/flutter_local_notifications). O paketin
gösterdiği bildirime dokunmak `watchOpened`'a ulaşmaz.

## Topic'ler

```dart
final result = await messaging.subscribeToTopic('news');
if (result case FireFailure(:final error)) {
  print('Not subscribed: $error');
}
```

Bir ad 1 ile 900 arasında karakterden oluşur: harf, rakam ya da `-_.~%`. Başka her şey, çağrı yapılmadan
`invalidTopic` ile hata verir. Herkes her topic'e abone olabilir, bu yüzden gizli kalması gereken mesajları
topic'e göndermeyin. Bir cihazın en fazla 2000 topic'i olabilir ve bunları listeleyen bir şey yoktur.

Web'de topic yoktur. Bir token'ı [sunucunuz abone
edebilir](https://firebase.google.com/docs/cloud-messaging/manage-topic-subscriptions).

## Daha fazlası

- [Rozet ve görseller](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/badge-and-images.tr.md):
  payload'da ne olmalı ve Xcode'daki adımlar.
- [Arka planda mesajlar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_messaging/doc/background-handler.tr.md):
  uygulamanızın yazması gereken fonksiyon.

## Kurulum

Bütün adımlar görselleriyle birlikte
[Firebase rehberinde](https://firebase.google.com/docs/cloud-messaging/flutter/get-started). Kısaca:

| Platform | Ne gerekir |
|---|---|
| iOS, macOS | Varsayılan olarak açık olan [method swizzling](https://firebase.google.com/docs/cloud-messaging/flutter/get-started): `Info.plist` içinde `FirebaseAppDelegateProxyEnabled` değerini `NO` yapmayın. Xcode'da **Push Notifications** ve iOS'ta ayrıca *Background fetch* ile *Remote notifications* seçili **Background Modes** capability'leri. Firebase konsolunda Settings > General > Cloud Messaging altında bir [APNs anahtarı](https://firebase.google.com/docs/cloud-messaging/flutter/get-started) |
| Android | Google Play servisleri olan Android 7 veya üstü |
| Web | `webVapidKey` için Settings > General > Cloud Messaging > Web Push certificates altında bir anahtar ve [`web/firebase-messaging-sw.js`](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages) service worker'ı |
| Windows, Linux | Kullanılamaz. Her çağrı `unsupportedPlatform` ile hata verir, `watchToken`'ın tek event'i bu hatadır ve mesaj gelmez |

## Paketi eklemek ne yapar?

Paket, uygulamanıza `firebase_messaging`'i ekler. O da siz hiçbir şey çağırmadan harekete geçer:

- **Uygulamayı açılışta kaydeder.** Firebase başlatılır başlatılmaz SDK bir token oluşturur ve uygulama ile
  cihaz hakkındaki verileri Firebase'e gönderir. iOS'ta Apple'a da kayıt olur.
- **Android:** uygulamaya `POST_NOTIFICATIONS`, `WAKE_LOCK` ve `com.google.android.c2dm.permission.RECEIVE`
  izinleri, manifest'ine de 9 bileşen daha eklenir.
- **iOS:** plugin, notification center'ın delegate'ini devralabilir. `UNUserNotificationCenter.delegate`
  atayan başka kodlar bundan etkilenebilir.
- **Boyut:** `firebase_core` zaten varsa bir Android uygulamasında yaklaşık 0,3 MB, bir iOS uygulamasında
  0,6 MB.

Kullanıcının onayını beklemek için otomatik başlatmayı kapatın. `ios/Runner/Info.plist` içinde:

```xml
<key>FirebaseMessagingAutoInitEnabled</key>
<false/>
```

`android/app/src/main/AndroidManifest.xml` içinde, `<application>`'ın içine:

```xml
<meta-data
    android:name="firebase_messaging_auto_init_enabled"
    android:value="false" />
```

Kullanıcı kabul ettiğinde açın. Cihaz bunu hatırlar:

```dart
await messaging.nativeMessaging.setAutoInitEnabled(true);
```

Uygulamanızda Firebase Analytics varsa onu da aynı şekilde kapatın. Nasıl yapılacağını
[Firebase rehberi](https://firebase.google.com/docs/cloud-messaging/flutter/get-started) anlatıyor.

## Hatalar

Her hatada `code`'u olan bir `MessagingError` bulunur. `error.isUnexpected`, sizin düzeltmeniz gerekenler
için true olur: `invalidTopic`, `parse`, `misconfigured` ve `unknown`. Bunları
`MessagingConfig(onUnexpectedError: ...)` ile bir çökme raporlama servisine gönderin.

Çağrılar 15 saniye sonra `timeout` ile hata verir. Native SDK işini daha sonra yine de bitirebilir.

iOS'ta ve web'de bağlantı olmaması için çoğu zaman ayrı bir kod yoktur. O durumda kod `unknown` olur ve
sistemin metnini taşır.

## Sınırlar

- **Installation id değil, token.** Firebase
  [token'ların yerine](https://firebase.google.com/docs/cloud-messaging/migrate/tokens-to-fids) Firebase
  installation id'lerini getiriyor. Bu paket hâlâ token kullanıyor, çünkü token'lar desteklediği bütün
  `firebase_messaging` sürümlerinde çalışıyor. Installation id'leri açan bir uygulama `getToken()`'dan
  `misconfigured` alır. Orada `nativeMessaging.register()` kullanın.
- **Android, uygulamayı başlatan mesajı tekrarlayabilir.** Firebase onu cihazda saklar. Android uygulamayı
  durdurur ve kullanıcı son uygulamalar listesinden geri dönerse, mesaj normalde tekrar gelir. Bu paket
  Firebase'in onu silmesini sağlar, ama uygulama bundan önce durdurulabilir. İkinci kez gelmesi sorun
  olacaksa id'yi uygulamanızın kendi depolamasında tutun:

  ```dart
  Future<void> openOnce(FireMessage<Push> message) async {
    final id = message.nativeMessage.messageId;
    if (id != null && id == await loadLastOpenedId()) return;
    if (id != null) await saveLastOpenedId(id);
    openChat(message.payload.chatId);
  }
  ```

- **Yeniden kurulumdan sonra iOS.** Uygulama, eski kurulumun izin penceresi açıkken yeniden kurulduysa,
  kullanıcı az önce cevap vermiş olsa bile `requestPermission()` `notAsked` döndürebilir. `getPermission()`
  bir an sonra doğruyu söyler. Bir simülatörde görüldü.
- **Web'de açılan mesaj yoktur.** Tarayıcı
  [mesajın linkini](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages) açar ya da
  kararı service worker'ınız verir.
- **`firebase_messaging` 16 ile iOS:** aynı mesaj uygulamayı arka planda zaten başlattıysa
  (`content-available`) dokunma kaybolur. Sürüm 17 bunu düzeltti.
- **Yerel bildirim yok**, kanal ve zamanlama da yok.
- **Henüz gerçek bir push ile test edilmedi.** Açılan mesajlar bir iOS 27 simülatöründe simüle edilmiş
  push'larla, hem uygulamanın başlatılması hem de arka plandaki bir uygulama için test edildi. Android ve
  web yalnızca Dart tarafında test edildi. Firebase'den token istenmedi.

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
