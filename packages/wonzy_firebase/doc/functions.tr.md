# Fonksiyon çağırma

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/functions.md) | **Türkçe**

```dart
import 'package:cloud_functions/cloud_functions.dart';
import 'package:wonzy_firebase/functions.dart';
```

```dart
final functions = WonzyFunctions(
  FirebaseFunctions.instanceFor(region: 'europe-west1'),
);
```

Bölge, fonksiyonun bölgesi olmalıdır. `FirebaseFunctions.instance`, `us-central1` demektir. İki bölgedeki
fonksiyonlar için bunlardan iki tane oluşturun.

`functions.dart` ayrı bir import'tur, yani onu kullanmayan uygulamada daha az kod olur. `cloud_functions`
plugin'i ise bu paketi kullanan her uygulamanın bağımlılığıdır. Siz bir fonksiyon çağırana kadar hiçbir şey
göndermez. Android'de uygulamaya `WAKE_LOCK` ve `com.google.android.c2dm.permission.RECEIVE` izinlerini ekler.

- [Bir kez tanımlayın, her yerden çağırın](#bir-kez-tanımlayın-her-yerden-çağırın)
- [Hatalar](#hatalar)
- [Zaman sınırı](#zaman-sınırı)
- [Ayarlar](#ayarlar)
- [Hiçbir şey tekrarlanmaz](#hiçbir-şey-tekrarlanmaz)
- [App Check](#app-check)
- [Başka bir adresteki fonksiyon](#başka-bir-adresteki-fonksiyon)
- [Emülatör](#emülatör)
- [Kapsam dışı](#kapsam-dışı)

## Bir kez tanımlayın, her yerden çağırın

Sunucudaki bir fonksiyon:

```js
exports.joinClub = onCall({ region: "europe-west1" }, async (request) => {
  const place = await join(request.auth?.uid, request.data.clubId);
  if (place > 30) {
    throw new HttpsError("failed-precondition", "The club is full.", { limit: 30 });
  }
  return { place };
});
```

Uygulamada:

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

`encode` ve `decode` JSON ile çalışır: `null`, `bool`, `num`, `String`, `List` ve key'leri `String` olan `Map`.
`DateTime`'ı metin ya da sayı olarak gönderin. Sayıları `num` olarak okuyun: JSON `5` ile `5.0`'ı ayırmaz ve
platformlar farklı tiplerle cevap verir.

`encode`, `jsonEncode`'da olduğu gibi `toJson` metodu olan bir nesne de döndürebilir. Başka bir şey döndürürse
hiçbir şey gönderilmez ve hata bunun ne olduğunu söyler. iPhone'da uygulamayı kapatacak olan `double.nan` da
buna dahildir. `decode` exception fırlatırsa sonuç yine bir hatadır.

Byte'ları base64 metin olarak gönderin. `Uint8List` çalışır ama sayı listesi olarak gider, bu da çok daha
uzundur.

İsteği ya da cevabı olmayan bir fonksiyon için `void` kullanın:

```dart
final leaveAll = functions.callable<void, void>(
  'leaveAllClubs',
  encode: (_) => null,
  decode: (_) {},
);
await leaveAll(null);
```

`callable` bir `FireCallable` döndürür. Fonksiyon gibi çağrılabilir; fonksiyonun `name`'i ve `timeout`'u vardır.
Cevap bir `FunctionsResult`'tır, yani `FireResult<T, FunctionsError>`'ın kısası.

## Hatalar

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

`details`, `HttpsError`'ın üçüncü argümanıdır. Metin seçmek için `message`'ı değil onu kullanın: `message`
çevrilmez ve web ona HTTP durum kodunu ekler.

Bir `FunctionsError`'da şunlar vardır:

| Özellik | Ne söyler? |
|---|---|
| `code` | Neyin yanlış gittiği; `switch` için. Sonraki sürümler yeni kodlar ekleyebilir, bu yüzden `_` ile bitirin |
| `details` | `HttpsError`'ın üçüncü argümanı, JSON olarak, ya da `null` |
| `function` | Fonksiyonun adı ya da sorgu kısmı olmadan adresi |
| `message`, `cause`, `stackTrace` | Metin, exception ve fırlatıldığı yer. Yalnızca loglar için |
| `isUnexpected` | Bu bir bug'a benziyor, aşağıdaki son sütuna bakın |

Fonksiyonunuz `parse` dışında her kodu fırlatabilir. Şunlar Firebase'den ya da bu paketten de gelir:

| Kod | Anlamı | `isUnexpected` |
|---|---|---|
| `unavailable` | Cevap yok, çoğunlukla cihaz çevrimdışı olduğu için | |
| `deadlineExceeded` | Zaman sınırı içinde cevap gelmedi | |
| `unauthenticated` | Kimse giriş yapmamış, oturum sona ermiş ya da App Check uygulamayı kabul etmemiş | |
| `permissionDenied` | Telefonlarda: Google Cloud, fonksiyonun herkes tarafından çağrılmasına izin vermiyor | |
| `notFound` | Bu bölgede böyle bir fonksiyon yok | |
| `resourceExhausted` | Bir kota doldu | |
| `invalidArgument` | `encode` exception fırlattı ya da JSON'da olmayan bir şey döndürdü. Fonksiyonunuz da fırlatabilir | evet |
| `internal` | Fonksiyon çöktü. Sebebi kendi logunda | evet |
| `parse` | `decode` cevabı okuyamadı. Fonksiyon işini yaptı | evet |
| `unknown` | Diğer her şey ile Windows'taki bütün çağrılar | evet |

`cancelled`, `alreadyExists`, `failedPrecondition`, `aborted` ve `outOfRange` sizin fonksiyonunuzdan gelir.
`unimplemented` ve `dataLoss` da öyledir, bu ikisi beklenmeyen hatalardır.

Beklenmeyenleri çökme raporlama servisinize gönderin:

```dart
final reporting = WonzyFunctions(
  FirebaseFunctions.instanceFor(region: 'europe-west1'),
  config: FunctionsConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

Bu paketin yazdığı hiçbir mesajda isteğin ya da cevabın verisi yoktur. Fonksiyonunuzun ya da SDK'nın mesajı
olduğu gibi iletilir. `cause` orijinal exception'dır ve her şeyi içerebilir.

Bilmeniz gereken üç şey:

- SDK'ların çevrimdışı bir cihaz için farklı kodları vardır. Bu paket hepsi için `unavailable` döndürür. Web'de
  yanlış bir ad ya da bölge de aynı görünür.
- Telefonlarda sona ermiş bir oturum, kullanıcı gerektirmeyen bir fonksiyona yapılan dahil her çağrının
  `unauthenticated` ile hata vermesine yol açar. Bu, id token'ın süresi dolunca, en geç bir saat sonra başlar: SDK
  önce onu yeniler, bu olmazsa hiçbir şey göndermez. Kullanıcının oturumunu kapatın ya da yeniden giriş yapmasını
  sağlayın.
- Fonksiyonunuz için iki kod kötü bir seçimdir. `invalid-argument` uygulamanın bir bug'ı sayılır, bu yüzden
  kullanıcının yazdığı bir şey için `failed-precondition` fırlatın. `internal` ise Apple platformlarında details'ını
  kaybeder; orada details'sız `unknown` da `unavailable` olarak gelir.

## Zaman sınırı

Bir çağrı 60 saniye bekler. Bir fonksiyon da varsayılan olarak en fazla bu kadar çalışabilir. Bunu
`FunctionsConfig`'te ya da tek bir fonksiyon için değiştirin:

```dart
final createReport = functions.callable<int, String>(
  'createReport',
  encode: (year) => {'year': year},
  decode: (answer) => answer! as String,
  timeout: const Duration(minutes: 5),
);
```

Sınır her şeyi sayar, oturumu ve App Check token'ını yenileme süresi de buna dahildir. SDK'ların sınırları bundan
sonra başlar ve Apple platformlarında yalnızca hiç veri gelmeyen süreyi sayar.

Sınır, fonksiyonu değil beklemeyi bitirir. Sunucuda da `timeoutSeconds` ayarlayın.

## Ayarlar

| `FunctionsConfig` ayarı | Varsayılan | Ne yapar? |
|---|---|---|
| `timeout` | 60 saniye | Fonksiyonun kendi sınırı yoksa bir çağrı ne kadar bekler? |
| `onUnexpectedError` | Yok | `isUnexpected` olan her hatayı alır. Onun fırlattığı şey dikkate alınmaz |

| `callable` parametresi | Varsayılan | Ne yapar? |
|---|---|---|
| `encode`, `decode` | Zorunlu | İsteği JSON'a, cevabı sizin tipinize çevirir |
| `timeout` | Config'teki | Bu fonksiyonun sınırı |
| `limitedUseAppCheckToken` | `false` | Bkz. [App Check](#app-check) |

Sıfır olan bir sınır `ArgumentError` fırlatır. `callableFromUri` da aynılarını alır. Geri kalan her şey SDK'dadır:
`functions.nativeFunctions` onun `FirebaseFunctions`'ıdır ve çağrıları `FirebaseFunctionsException` fırlatır.

## Hiçbir şey tekrarlanmaz

`unavailable` ve `deadlineExceeded` sonrasında fonksiyonun çalışıp çalışmadığını kimse bilmez. Bu paket tekrar
denemez, çünkü ikinci çağrı ikinci bir e-posta gönderebilir ya da parayı iki kez çekebilir. SDK'nın altındaki
HTTP istemcisi, bağlantı koptuğunda bir isteği yine de iki kez gönderebilir. Kullanıcılar da iki kez dokunur.

Bu yüzden yan etkisi olan bir fonksiyon tekrarlanan çağrıyı tanısın: uygulamanın her işlem için bir kez
oluşturduğu bir id gönderin, sonucu onunla saklayın ve aynı id tekrar gelirse aynı cevabı verin. O zaman tekrar
çağırmak güvenlidir:

```dart
var order = await placeOrder((id: orderId, item: 'book'));
if (order.errorOrNull?.code == FunctionsErrorCode.unavailable) {
  order = await placeOrder((id: orderId, item: 'book'));
}
```

Çevrimdışıyken de hiçbir şey kuyruğa alınmaz. Bekleyebilecek bir iş için doküman yazın: Firestore onu cihaz
çevrimiçi olana kadar saklar ve bu yazma bir fonksiyonu tetikleyebilir.

## App Check

Uygulamada App Check varsa her çağrı onun token'ını taşır, burada kod gerekmez. `enforceAppCheck` kullanan
bir fonksiyon, geçerli token olmadan `unauthenticated` ile cevap verir. Bu kod, giriş yapmamış bir kullanıcı
için dönen kodla aynıdır, bu yüzden ikisini de kontrol edin.

`consumeAppCheckToken` ile sunucu her token'ı kullanılmış olarak işaretler. Kullanılmış bir token'ı kendiliğinden
reddetmez: fonksiyonunuz `request.app.alreadyConsumed`'u okuyup hata fırlatmalıdır. Böyle bir fonksiyonu
`limitedUseAppCheckToken: true` ile tanımlayın. O zaman her çağrı önce yeni bir token alır; bu zaman alır ve
sağlayıcının kotasından düşer.

## Başka bir adresteki fonksiyon

```dart
final quote = functions.callableFromUri<void, String>(
  Uri.parse('https://api.example.com/quote'),
  encode: (_) => null,
  decode: (answer) => answer! as String,
);
```

Kendi alan adınız ya da başka bir proje için. İkinci nesil fonksiyonlar buna ihtiyaç duymaz: adları ve bölgeleri
yeter. Adres verildiğinde bölge ve emülatör dikkate alınmaz.

SDK bu adrese kullanıcının id token'ını ve App Check token'ını gönderir. Bu yüzden `https` kullanın, adresi
uygulamanın içine yazın, asla bir linkten ya da dokümandan almayın.

## Emülatör

```dart
functions.nativeFunctions.useFunctionsEmulator('localhost', 5001);
```

Bilgisayarınızdaki emülatörü çağıran bir iPhone, gönderilecek bir token (kullanıcının, App Check'in ya da
Messaging'in) olur olmaz `unauthenticated` ile hata verir: SDK başka bir makineye `http` üzerinden token göndermez.
`cloud_functions` 7.0.0'dan itibaren `allowInsecureTokenAttachment` debug build'lerde buna izin verir. Simülatörde
böyle bir sorun yoktur.

## Kapsam dışı

Cevabını stream olarak gönderen fonksiyonlar. Bu paketin izin verdiği en eski `cloud_functions` sürümünde bu
fonksiyonların hatalarında kod yoktur ve Android'de adresle açılan bir stream'in isteği kaybolur.
`functions.nativeFunctions.httpsCallable(name).stream()` kullanın, tercihen 7.2.0 veya üstüyle.
