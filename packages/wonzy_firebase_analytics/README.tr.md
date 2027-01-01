# wonzy_firebase_analytics

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_analytics/README.md) | **Türkçe**

Flutter için Firebase Analytics: event'leri bir kez tanımlarsınız, onlarda bir sorun olduğunda bu paket size
söyler. Analytics bunu kendisi yapmaz: adı çok uzun bir event yok olur, 101 karakterlik bir metin
event'inden kaybolur, hem de exception olmadan ve kodunuzda hiçbir iz bırakmadan.

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
ailesinin parçasıdır ve onsuz da çalışır.

| Android | iOS | macOS | Web | Windows | Linux |
|---|---|---|---|---|---|
| Var | Var | Var | Var | Yok: çağrılar `unsupportedPlatform` döndürür | Yok: Firebase'in kendisi başlamaz |

**Kurmadan önce [kendiliğinden ne yaptığını](#kendiliğinden-ne-yapar) okuyun.** Analytics, siz tek satır kod
yazmadan, uygulama açılır açılmaz veri toplamaya başlar.

**Bu sayfada:**
[Hızlı başlangıç](#hızlı-başlangıç) ·
[Bütün çağrılar](#bütün-çağrılar) ·
[Loglama hata verdiğinde](#loglama-hata-verdiğinde) ·
[Analytics'in yine de dışarıda bıraktıkları](#analyticsin-yine-de-dışarıda-bıraktıkları) ·
[Ekranlar](#ekranlar) ·
[Kullanıcı](#kullanıcı) ·
[Kendiliğinden ne yapar?](#kendiliğinden-ne-yapar) ·
[Uygulamayı veri toplama kapalıyken başlatma](#uygulamayı-veri-toplama-kapalıyken-başlatma) ·
[Diğer her şey](#diğer-her-şey)

## Hızlı başlangıç

```sh
flutter pub add wonzy_firebase_analytics firebase_analytics firebase_core
```

```dart
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:wonzy_firebase_analytics/wonzy_firebase_analytics.dart';
```

Her event'i bir kez tanımlayın. Parametresi yoksa bir sabit yeter. Varsa constructor'ı parametreleri
adlandıran bir sınıf yazın; böylece kimse birini yanlış yazamaz ya da unutamaz:

```dart
const searchOpened = AnalyticsEvent('search_opened');

final class ClubJoined extends AnalyticsEvent {
  ClubJoined({required String kind, required int members})
    : super('club_joined', {'kind': kind, 'members': members});
}
```

Tek bir `WonzyAnalytics` oluşturun ve her yerde onu kullanın:

```dart
final analytics = WonzyAnalytics(
  FirebaseAnalytics.instance,
  onUnexpectedError: (error) => report(error, error.stackTrace),
);
```

```dart
analytics.log(searchOpened);
analytics.log(ClubJoined(kind: 'chess', members: 12));
```

## Bütün çağrılar

| Çağrı | Ne yapar? | Sınırlar. Aşılırsa hiçbir şey gönderilmez |
|---|---|---|
| `log(event)` | Bir `AnalyticsEvent`'i `name`'i ve `parameters`'ı ile gönderir | Aşağıya bakın |
| `logScreenView(name, screenClass: ...)` | Kullanıcının bu ekranı gördüğünü söyler | 1 ile 500 karakter arası metinler |
| `setUserId(id)` | Bundan sonrasını uygulamanızın bir kullanıcısına bağlar | 1 ile 256 karakter arası |
| `setUserProperty(name, value: ...)` | Grupları karşılaştırmak için kullanıcıyı tanımlar | En fazla 24 karakterlik bir ad, en fazla 36 karakterlik bir değer |
| `setConsent(...)` | Kullanıcının neyi kabul ettiğini Google'a söyler | |
| `setCollection(enabled: ...)` | Her şeyi açar ya da kapatır | |

Her biri bir `AnalyticsResult` döndürür, yani `FireResult<T, AnalyticsError>`'ın kısasını. Bir event için:

- Ad 1 ile 40 arası harf, rakam ve `_`'den oluşur ve harfle başlar. Her dilin harfleri olur. `Share` ile `share`
  iki ayrı event'tir. Aynısı parametre adları için de geçerlidir.
- Adlar `firebase_`, `google_` ya da `ga_` ile başlayamaz; `error` ve `session_start` gibi bazı adlar da
  Firebase'e ayrılmıştır.
- Değer bir metin ya da sayıdır. `bool` için 1 ve 0 gönderin. `null` olan bir parametre dışarıda bırakılır.

Bir user property'nin adı da aynı kurallara uyar, ama yalnızca a'dan z'ye harflerle. Burada da bazı adlar ayrılmıştır,
örneğin `user_id`.

## Loglama hata verdiğinde

Loglama uygulamayı asla bozmaz. Hiçbir çağrı exception fırlatmaz, hiçbir future hatayla bitmez ve linter
`await` istemez. Event kullanıcınızın umurunda değildir, yani gösterecek bir şey yoktur.

Sizin umurunuzda olmalı, çünkü her hata uygulamadaki bir bug'dır. Bu yüzden `onUnexpectedError`'a bir
`AnalyticsError` gider. O yoksa debug build hatayı konsola yazar:

```text
AnalyticsError(invalidValue, message: Event "club_joined": "isNew" is a bool. Only a String or a num can be sent.)
```

| Kod | Sebep |
|---|---|
| `invalidName` | Ad boş ya da çok uzun, harfle başlamıyor ya da içinde harf, rakam ve `_` dışında bir şey var |
| `reservedName` | Ad ya da `firebase_` gibi başlangıcı Firebase'e ait |
| `tooManyParameters` | 100'den fazla |
| `invalidValue` | Metin çok uzun, kullanıcı id'si ya da ekran adı boş, ya da değer ne metin ne sayı |
| `unsupportedPlatform` | Uygulama Windows'ta çalışıyor. Beklenen bir durum, bu yüzden raporlanmaz |
| `unknown` | SDK bir şey fırlattı. `message` ve `cause`'a bakın |

Bunlar, hatanın `code`'unda olan `AnalyticsErrorCode` değerleridir. `isUnexpected`, `unsupportedPlatform`
dışında hepsi için `true`'dur. Bu paketin bulduğu bir yanlışta `message` event'in, parametrenin ya da user
property'nin adını söyler, yanlış bir event'te `stackTrace` onu loglayan satıra götürür. `unknown`'da `message`
SDK'nın metnidir, exception Firebase'den değilse `cause` `null` olur.

- **Hata, hiçbir şeyin gönderilmediği anlamına gelir.** Analytics, event'i yanlış parametre olmadan
  gönderirdi ve raporunuzda bir boşluk kalırdı.
- **Başarı, event'in SDK'da olduğu anlamına gelir.** Daha sonra gönderilir, çevrimdışı kaldıktan sonra da.
  Ulaşıp ulaşmadığını kimse söylemez. Event'lerin ulaştığını görmek için
  [DebugView](https://firebase.google.com/docs/analytics/debugview) kullanın.
- **Hatada kullanıcınızın verisi yoktur.** Event'in ve parametrenin adını söyler, değeri asla. Yalnızca
  `unknown`'da SDK'nın metni olduğu gibi iletilir. Kuralları çiğneyen bir ad da hatada yer almaz, çünkü o ad
  veriden oluşmuş olabilir.

## Analytics'in yine de dışarıda bıraktıkları

Bazı sınırlar planınıza bağlıdır ve uygulama hangi planda olduğunuzu bilemez. Böyle bir sınırı aşan event
gönderilir ve Analytics bir kısmını sessizce atar:

| | Analytics 360 olmadan | Analytics 360 ile. Fazlası hatadır |
|---|---|---|
| Bir event'in parametre sayısı | 25 | 100 |
| Bir metnin karakter sayısı | 100 | 500 |

Bir web sayfası hakkındaki üç metin Analytics 360 olmadan da daha uzun olabilir: `page_title` 300 karakter,
`page_referrer` 420, `page_location` 1000.

- **Debug build ikisi için de uyarı yazar.** Release build hiçbir şey söylemez. Bu yüzden uzun olabilecek bir
  metni, örneğin kullanıcının yazdığını, event'i tanımlarken kısaltın.
- **`value` için bir `currency` gerekir**, `EUR` gibi üç harfli. O olmadan Analytics, `purchase`'ın ve key
  event olarak işaretlediğiniz her event'in değerini siler ve geliriniz raporda eksik kalır. Debug build
  `purchase` için uyarır. Hangi event'lerin key event olduğunu ise bilmez.
- **Farklı adlar sayılır.** Bir kullanıcının uygulaması 500 farklı event adı gönderebilir, Analytics 360 ile
  2.000. Web'de sınır yoktur. Bir projede 25 user property olabilir, 360 ile 100.

Gerisi `AnalyticsEvent`'in API dokümantasyonunda.

## Ekranlar

Firebase'in, navigator'ın route'ları için bir observer'ı var. Olduğu gibi kullanılır:

```dart
final observer = FirebaseAnalyticsObserver(
  analytics: analytics.nativeAnalytics,
  // All clubs are one screen: '/clubs/x7Qz' becomes '/clubs'.
  nameExtractor: (route) => route.name?.split('/').take(2).join('/'),
);
```

Bunu `MaterialApp`'inizin `navigatorObservers` listesine ekleyin. `nameExtractor` olmadan route'un tam adını,
içindeki bütün id'lerle birlikte gönderir.

Route'u olmayan şeyleri, örneğin bir sekmeyi, kendiniz loglarsınız:

```dart
analytics.logScreenView('clubs', screenClass: 'ClubsTab');
```

Analytics uygulama açıldığında kendisi de bir ekran loglar. Flutter uygulamasında bu, uygulamanın tek native
view'udur ve hiçbir şey anlatmaz. Nasıl kapatılacağı aşağıdaki tabloda.

## Kullanıcı

```dart
analytics.setUserId(userId);
analytics.setUserProperty('favorite_kind', value: 'chess');
```

`null` bunları siler. Kullanıcı çıkış yaptığında bunu yapın. Google, bir kişiyi tanımlayan verileri (örneğin
e-posta adresini) event'lerde, id'de ya da property'lerde
[yasaklıyor](https://support.google.com/analytics/answer/6366371). Bunu sizin yerinize kimse kontrol etmez.

## Kendiliğinden ne yapar?

SDK Firebase ile birlikte başladığı için aşağıdakilerin olması için paketi kurmak yeterlidir:

- İlk açılış, her oturum, her uygulama güncellemesi ve uygulamada geçirilen süre gibi
  [event'leri loglar](https://support.google.com/analytics/answer/9234069); cihaz modeli, dil ve ülke
  bilgisiyle birlikte.
- Android'de uygulamanıza izinler ekler. Bunlardan biri reklam kimliği içindir
  (`com.google.android.gms.permission.AD_ID`). Bunu Play Console'da beyan etmeniz gerekir.
- [App Store](https://firebase.google.com/docs/ios/app-store-data-collection) ve
  [Google Play](https://firebase.google.com/docs/android/play-data-disclosure) veri formlarındaki
  cevaplarınız değişir.
- Uygulama Android'de yaklaşık 0,6 MB, iOS'ta 1,6 MB büyür. Firestore, Auth ve Storage'ın yanında biraz daha
  az.

## Uygulamayı veri toplama kapalıyken başlatma

Yasanın onay istediği yerlerde, kullanıcı kabul etmeden hiçbir şey toplanamaz. Android, iOS ve macOS'ta bunu
kodla yapmak için çok geçtir, bu yüzden uygulamanın dosyalarında kapatın.

`android/app/src/main/AndroidManifest.xml`, `<application>` içinde:

```xml
<meta-data android:name="firebase_analytics_collection_enabled" android:value="false" />
```

`ios/Runner/Info.plist` ve `macos/Runner/Info.plist`:

```xml
<key>FIREBASE_ANALYTICS_COLLECTION_ENABLED</key>
<false/>
```

Kullanıcı kabul ettiğinde açın, fikrini değiştirdiğinde kapatın:

```dart
Future<bool> saveChoice({required bool agreed}) async {
  final consent = await analytics.setConsent(
    analyticsStorage: agreed,
    adStorage: false,
    adUserData: false,
    adPersonalization: false,
  );
  final collection = await analytics.setCollection(enabled: agreed);
  return consent.isSuccess && collection.isSuccess;
}
```

Bu ikisi için `await` kullanmaya değer: hata verirlerse kullanıcı seçtiği şeyi almaz.

- Android, iOS ve macOS'ta cihaz ikisini de hatırlar ve bunlar dosyalardaki değerlerin önüne geçer. Seçim
  değiştiğinde çağırın.
- Web'de hiçbir şey hatırlanmaz ve Analytics herhangi bir metodun ilk çağrısıyla başlar, `setCollection` da
  buna dahildir. Yani kullanıcı kabul etmeden hiçbir şey çağırmayın, sonrasında da her açılışta `saveChoice`
  çağırın. Fikrini değiştirirse bir kez daha çağırın, bir sonraki açılıştan itibaren hiçbir şey çağırmayın.
- `setConsent` tek başına Analytics'i durdurmaz. Onay olmadan
  [daha az veri](https://developers.google.com/tag-platform/security/guides/app-consent) gönderir. Onu
  yalnızca `setCollection` kapatır.

Aynı dosyalarda daha fazlası kapatılabilir:

| Ne | Android | iOS ve macOS |
|---|---|---|
| Native view'un ekranı | `google_analytics_automatic_screen_reporting_enabled` | `FirebaseAutomaticScreenReportingEnabled` |
| Reklam kimliği | `google_analytics_adid_collection_enabled` | Aşağıya bakın |
| Kişiselleştirilmiş reklamlar | `google_analytics_default_allow_ad_personalization_signals` | `GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS` |

iOS'ta reklam kimliğini okuyan kısım build'in dışında bırakılabilir. Swift Package Manager kullanan bir
uygulama build sırasında `FIREBASE_ANALYTICS_WITHOUT_ADID=true` değişkenini ayarlar. CocoaPods kullanan bir
uygulamanın `Podfile`'ının en üstünde `$FirebaseAnalyticsWithoutAdIdSupport = true` bulunur. Biri diğerinin
yerine çalışmaz.

Bu hukuki tavsiye değildir. Her biri hakkında daha fazlası Firebase'in
[dokümantasyonunda](https://firebase.google.com/docs/analytics/configure-data-collection).

## Diğer her şey

`analytics.nativeAnalytics` SDK'nın kendi nesnesidir. Ürün listeleri gönderen bir mağaza için ya da bir
cihazın verilerini `resetAnalyticsData` ile silmek için onu kullanın. Çağrıları kontrol edilmez ve exception
fırlatabilir.

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
