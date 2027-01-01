# App Check

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/app-check.md) | **Türkçe**

Firebase anahtarlarınız uygulamanızın her kopyasında bulunur. Yani herkes onları çıkarıp projenizi bir
script ile çağırabilir. App Check sayesinde Android, Apple ya da reCAPTCHA çağrının gerçek uygulamanızdan
geldiğini doğrular, Firebase de diğerlerini reddeder. Firestore, Storage, Auth (önizleme), Realtime Database
ve callable function'larla çalışır.

Diğerlerinin yerini tutmaz:

- **Security Rules** bir kullanıcının ne yapabileceğine karar verir. Biri gerçek uygulamanızla da zarar
  verebilir.
- **Auth** kullanıcının kim olduğunu söyler. App Check yalnızca hangi uygulama olduğunu söyler.
- [Dokümantasyonun](https://firebase.google.com/docs/app-check) dediği gibi birçok script'i durdurur, hepsini
  değil.

Bu paket App Check'i sarmaz, sarmasına da gerek yoktur: plugin için yapmanız gereken tek bir çağrı vardır ve
Firebase kanıtı diğer ürünlerin çağrılarına kendisi ekler.

## Plugin'i eklemeden önce

`firebase_app_check`, iOS ve macOS'ta kurulur kurulmaz harekete geçer. Siz `activate()` çağırana kadar, başka
bir ürün bir şey gönderdiğinde Apple'dan DeviceCheck token'ı ister. Bu yüzden paketi ve çağrıyı aynı
değişiklikte ekleyin, kaldırırken de birlikte kaldırın.

Firebase konsolunda Security > App Check > Apps altında, Flutter ile yapılmamış olanlar dahil projedeki
[bütün uygulamaları kaydedin](https://firebase.google.com/docs/app-check/flutter/default-providers).

| Platform | Sağlayıcı | Ne gerekir |
|---|---|---|
| Android | [Play Integrity](https://firebase.google.com/docs/app-check/android/play-integrity-provider) | Google Play'in imzalamada kullandığı sertifikanın SHA-256'sı ve Play Console'da bağlanmış Cloud projesi |
| iOS, macOS | [App Attest](https://firebase.google.com/docs/app-check/ios/app-attest-provider), App Attest olmayan cihazda [DeviceCheck](https://firebase.google.com/docs/app-check/ios/devicecheck-provider) | Xcode'da environment değeri `production` olan App Attest capability'si ve Apple'dan bir DeviceCheck anahtarı |
| Web | [reCAPTCHA Enterprise](https://firebase.google.com/docs/app-check/web/recaptcha-enterprise-provider) | Alan adınız için bir site anahtarı. `localhost`'u asla eklemeyin |
| Windows | Yok. `WindowsCustomProvider`, token'ları sizin sunucunuzdan alır | Admin SDK kullanan bu sunucu |

Play Integrity, App Attest ve reCAPTCHA'nın kendi
[sınırları ve fiyatları](https://firebase.google.com/docs/app-check#quotas_limits) vardır.

## Etkinleştirme

```dart
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
```

```dart
Future<void> activateAppCheck(FirebaseAppCheck appCheck) async {
  const given = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');
  final debugToken = given.isEmpty ? null : given;
  try {
    await appCheck.activate(
      providerAndroid: kDebugMode
          ? AndroidDebugProvider(debugToken: debugToken)
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? AppleDebugProvider(debugToken: debugToken)
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      providerWeb: kDebugMode
          ? WebDebugProvider(debugToken: debugToken)
          : ReCaptchaEnterpriseProvider('your-site-key'),
    );
  } on FirebaseException catch (error) {
    // Web: the browser knows another key from the last visit. See below.
    if (error.code != 'already-initialized') rethrow;
  }
}
```

Bunu `Firebase.initializeApp()`'ten hemen sonra, herhangi bir şey doküman okumadan ya da kimin giriş
yaptığını sormadan önce çağırın:

```dart
Future<void> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await activateAppCheck(FirebaseAppCheck.instance);
}
```

`activate()` sağlayıcıyı seçer. Kanıtı beklemez, yani çevrimdışıyken de çalışır.

**Web'de bu seçimi ayrıca hatırlar.** Plugin, sağlayıcıyı ve anahtarı tarayıcıda saklar. Bir sonraki
ziyarette `Firebase.initializeApp()`, sizin kodunuz çalışmadan App Check'i bunlarla başlatır. Anahtarı ya da
sağlayıcıyı değiştirdiğinizde, geri dönen her kullanıcıda eskisi çalışıyor olur. `activate()` o zaman
`already-initialized` ile hata verir ve yeni anahtar bir sonraki ziyaretten itibaren geçerli olur. Bu
yüzden:

- Yukarıdaki `catch`'i koruyun. O olmadan bu kullanıcıların uygulaması açılmaz.
- Eski anahtarı ancak artık kimse kullanmıyorsa silin.
- App Check'i bırakmak için çağrıyı kaldırmak yetmez. Plugin'i de kaldırın.

**Windows'ta**, bir `WindowsCustomProvider`'ınız yoksa **bunu release build'de çağırmayın**. `providerWindows`
verilmezse `activate()` her build'de `WindowsDebugProvider`'ı alır. Windows uygulamanızın sağlayıcısız
kullandığı bir ürün için de App Check'i zorunlu kılmayın.

İki şey iOS ve macOS'un seçiminizi görmezden gelmesine yol açar:

- `AppDelegate` içindeki `FirebaseApp.configure()`. Onu çıkarın: bunu `Firebase.initializeApp()` yapar.
- 0.5.2'den eski `firebase_app_check` ile Flutter 3.50 veya üstü.

## Simülatörler, emülatörler ve CI

Bunlar gerçek olduklarını kanıtlayamaz. Debug build bunun yerine bir debug token kullanır. Token'ı konsolda
App Check > Apps > Manage debug tokens altında kaydedersiniz.

- **Kendi bilgisayarınızda:** uygulamayı token olmadan başlatın. SDK bir tane oluşturur ve Xcode'un loguna,
  logcat'e ya da tarayıcı konsoluna yazar. Bir kez kaydedin.
- **CI'da:** konsolda bir token oluşturun ve CI servisinin secret'larında saklayın:

  ```sh
  flutter test integration_test --dart-define=APP_CHECK_DEBUG_TOKEN="$APP_CHECK_DEBUG_TOKEN"
  ```

Debug token'ı olan herkes, herhangi bir makineden App Check'i geçer. Bu yüzden:

- **Asla release build'de olmasın.** `kDebugMode` bir sabittir, yani derleyici debug sağlayıcılarını ve
  token'ı release ve profile build'lerin dışında bırakır. Onu uygulama çalışırken okunan bir ayarla
  değiştirmeyin ve token'ı release build'e vermeyin.
- **Asla repository'de olmasın.** `launch.json`'da ya da commit edilen bir `--dart-define-from-file`
  dosyasında da olmasın.
- Her kişi ve her CI servisi için ayrı token. Artık gerekmiyorsa ya da başka biri görmüş olabilirse konsoldan
  silin.

## Kimseyi dışarıda bırakmadan açmak

Yukarıdaki adımlardan sonra henüz hiçbir şey reddedilmez. Reddetme, her ürün için ayrı ayrı açtığınız
*enforcement* (zorunlu kılma) ile başlar. O andan itibaren uygulamanızın App Check'siz bütün sürümleri
çalışmaz olur ve bu, kullanıcıların kurmadığı bir güncellemeyle düzeltilemez. Bu yüzden:

1. Bütün uygulamaları kaydedin ve `activate()` çağıran bir sürüm yayınlayın.
2. Bekleyin. Konsol her ürün için kaç isteğin
   [doğrulandığını](https://firebase.google.com/docs/app-check/monitor-metrics) gösterir. *Outdated client*,
   eski sürümü kullanan kullanıcılarınızdır.
3. Bu kullanıcılardan güncelleme yapmalarını isteyin. "Lütfen güncelleyin" ekranı, ona ihtiyaç duymadan önce
   uygulamada bulunmalıdır.
4. İsteklerin neredeyse tamamı doğrulandığında bir ürün için
   [enforcement'ı açın](https://firebase.google.com/docs/app-check/enable-enforcement). 15 dakika sürebilir.
   Bir sonrakine geçmeden önce birkaç gün sayılara ve destek taleplerinize bakın. Auth en sona kalsın: o
   olmadan kimse giriş yapamaz.
5. Callable function'lar o listede yoktur. Her biri için bu ayar kendi kodunda ayrıca açılır:
   [`enforceAppCheck`](https://firebase.google.com/docs/app-check/cloud-functions).

Henüz kimsenin kullanmadığı bir uygulama 2. ve 3. adımı atlayabilir.

## Reddedilen bir çağrı nasıl görünür?

Hiçbir ürün bunun App Check olduğunu açıkça söylemez:

| Ürün | Android, iOS, macOS | Web |
|---|---|---|
| Firestore | `permissionDenied`, Security Rules'tan gelen gibi | Aynısı |
| Storage | `unauthenticated` | `permissionDenied` |
| Auth | `unknown`, `message` içinde "Firebase App Check token is invalid" ile | `unknown`. `cause` içindeki exception'ın kodu `firebase-app-check-token-is-invalid.` |
| Functions | `unauthenticated`, SDK'nın bir kodu | Aynısı |

- **Yalnızca `unauthenticated` geldi diye kullanıcının oturumunu kapatmayın.** Burada yeniden giriş yapmak
  işe yaramaz. Birinin giriş yapmış olup olmadığını `WonzyAuth.currentUser` söyler.
- Auth `unknown` döndürür, yani `AuthConfig.onUnexpectedError` çağrılır. Diğer ürünler orada hiçbir şey
  söylemez, çünkü böyle bir kod normaldir. Konsoldaki sayıları izleyin.
- Firestore'a çevrimdışıyken yapılan bir yazma, gönderildiğinde reddedilir. Bunu `WriteReceipt.settled`
  söyler, bkz. [çevrimdışı yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.tr.md).
- Kanıt alamayan bir cihaz çağrılarını yine de gönderir. Bunlar ancak enforcement'ı açtığınızda hata verir.

Tablo, SDK'ların kaynak kodundan ve diğer geliştiricilerin bildirdiklerinden geliyor. App Check'i zorunlu
kılan bir projeyle denemedik.
