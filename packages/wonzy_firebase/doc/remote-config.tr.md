# Güncelleme yayınlamadan değer değiştirme

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/remote-config.md) | **Türkçe**

```dart
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:wonzy_firebase/remote_config.dart';
```

```dart
final config = WonzyRemoteConfig(FirebaseRemoteConfig.instance);
```

Bunlardan bir tane oluşturun ve her yerde onu kullanın. `remote_config.dart` ayrı bir import'tur, yani onu
kullanmayan uygulamada daha az kod olur. `firebase_remote_config` plugin'i ise bu paketi kullanan her uygulamanın
bağımlılığıdır.

Uygulamaya sahip olan herkes bütün değerleri okuyabilir. Oraya asla bir anahtar ya da şifre koymayın.

- [Her parametreyi bir kez tanımlayın](#her-parametreyi-bir-kez-tanımlayın)
- [Değer okuma](#değer-okuma)
- [Konsolda yanlış bir değer](#konsolda-yanlış-bir-değer)
- [Yeni değerleri alma](#yeni-değerleri-alma)
- [Ayarlar](#ayarlar)
- [Canlı güncellemeler](#canlı-güncellemeler)
- [Platformlar](#platformlar)

## Her parametreyi bir kez tanımlayın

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

Bunların her biri, `name`'i ve `defaultValue`'su olan bir `RemoteParameter`'dır.

Varsayılan değer yalnızca koddadır, yani eşit tutmanız gereken bir `setDefaults` yoktur. Bir enum değerinin adı,
konsoldaki metnin kendisidir.

## Değer okuma

```dart
final limit = config.value(Parameters.maxMembers);
```

`value` asla beklemez ve asla exception fırlatmaz, yani bir build metodu onu çağırabilir. Uygulamanın getirip etkin
kıldığı son değeri döndürür. Cihaz bu değeri saklar, yani bir sonraki açılışta ve çevrimdışıyken de oradadır.

Şu durumlarda varsayılan değeri alırsınız:

- bu cihazdaki ilk başarılı `refresh`'ten önce,
- konsolda değer yoksa ya da "Use in-app default" yazıyorsa,
- konsoldaki değer yanlış tipteyse,
- web'de ayrıca her açılıştan sonra, başarılı olsun olmasın ilk `refresh` bitene kadar.

## Konsolda yanlış bir değer

Uygulamanın sayı okuduğu yere biri `many` yazdı. Uygulama çökmez; SDK'da olduğunun aksine `0` da almaz. Varsayılan
değeri alır, siz de uygulamanın her açılışında her yanlış değer için bir kez hata alırsınız:

```dart
final reporting = WonzyRemoteConfig(
  FirebaseRemoteConfig.instance,
  options: RemoteConfigOptions(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

`error.code` `invalidValue`, `error.parameter` ise parametrenin adıdır. Bu callback'i vermezseniz hatadan
kimsenin haberi olmaz.

Neler uyar:

| Parametre | Uyan değerler |
|---|---|
| `RemoteBool` | Büyük küçük harf fark etmeden `true` ve `false`, `1` ve `0` |
| `RemoteInt` | Tam sayı, `5.0` ya da `1e3` olarak da. `2.5` uymaz |
| `RemoteDouble` | Her sayı, ama `NaN` ve `Infinity` değil |
| `RemoteString` | Her şey |
| `RemoteEnum` | Değerlerden birinin adı, büyük küçük harfi aynı |
| `RemoteJson` | `decode`'un exception fırlatmadan kabul ettiği bir nesne |

Siz enum'a bir değer eklemeden önce yayınlanan uygulama o değeri bilmez. Yeni bir değeri yalnızca yeni sürümlere
verin, bunun için konsolda sürüme bağlı bir koşul kullanın.

## Yeni değerleri alma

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

Bunu uygulama açılırken çağırın. Değerleri getirir ve etkin kılar. Bunu bekleyen bir uygulama en fazla 15 saniye
bekler, süreyi `RemoteConfigOptions.timeout` ile değiştirebilirsiniz. Beklemeyen bir uygulama önce eski değerleri,
bir sonraki build'de yenilerini gösterir.

`refresh` her seferinde sunucuya sormaz. Son değerlerin üzerinden `minimumFetchInterval` (varsayılan olarak
12 saat) geçmediyse o değerlerle başarılı sonuç döndürür. Yani canlı güncelleme kullanmıyorsanız konsoldaki
bir değişikliğin gelmesi için 12 saate kadar süre ve bir refresh gerekir. Geliştirirken bu süreyi kısaltın:

```dart
final debugConfig = WonzyRemoteConfig(
  FirebaseRemoteConfig.instance,
  options: const RemoteConfigOptions(minimumFetchInterval: Duration.zero),
);
```

Uygulamayı böyle yayınlamayın. Yoksa sunucu çok sık soran cihazları reddeder ve SDK, her seferinde uzayan ve
birkaç saate kadar çıkan bir ara verir. Android'de bu ara uygulama yeniden başlatıldıktan sonra da sürer.

| Kod | Anlamı | `isUnexpected` |
|---|---|---|
| `unavailable` | Cevap yok, çoğunlukla cihaz çevrimdışı olduğu için. Windows'ta her hata | |
| `timeout` | Zaman sınırı içinde cevap gelmedi | |
| `tooManyRequests` | SDK ara veriyor | |
| `serverError` | Sunucu hatayla cevap verdi | |
| `cancelled` | Araya başka bir fetch girdi. Yalnızca iPhone ve Mac'lerde | |
| `permissionDenied` | Google Cloud'da Remote Config API'si kapalı. Web'de `serverError` | evet |
| `invalidValue` | Bir değer yanlış tipte. Bunu yalnızca `onUnexpectedError` alır | evet |
| `updatesUnavailable` | Canlı güncellemeler şu anda çalışmıyor. Yalnızca `watchUpdates`'te olur | |
| `unsupportedPlatform` | Bu platformda canlı güncelleme yok. Yalnızca `watchUpdates`'te olur | |
| `unknown` | Diğer her şey | evet |

SDK'lar bunları ayırmada eşit derecede iyi değildir:

- Çevrimiçi bir cihazda sürekli `unavailable` geliyorsa `error.message`'ı okuyun. Telefonlardaki SDK'lar,
  örneğin yanlış bir API anahtarı yüzünden uygulamayı kaydedemediklerinde de aynı kodu kullanır.
- `tooManyRequests` her zaman uygulamanızın çok sık sorduğu anlamına gelmez. Sunucunun kendi sorunu olduğunda da SDK
  aynı arayı verir. Web'de refresh bu ara boyunca bekler, yani bu kod ancak zaman sınırının sonunda gelir.
- iPhone ve Mac'lerde SDK aynı anda tek bir fetch çalıştırır. Canlı güncellemenin fetch'i sürerken yapılan bir
  `refresh`, değerler `minimumFetchInterval`'dan eskiyse `cancelled` ile hata verir; ilk `refresh` diğerini de
  bitirir. İlk `refresh`'in `watchUpdates`'ten önce gelmesinin sebebi budur.

`refresh` bir `RemoteConfigResult` döndürür, yani `FireResult<T, RemoteConfigError>`'ın kısasını. Hatada bir
`RemoteConfigErrorCode` olan `code`, bir parametreyle ilgiliyse `parameter`, `isUnexpected` ve loglarınız için
`message`, `cause` ve `stackTrace` vardır. Bu üçü, değerin bir kısmını içerebilir.

## Ayarlar

| `RemoteConfigOptions` ayarı | Varsayılan | Ne yapar? |
|---|---|---|
| `timeout` | 15 saniye | `refresh` ne kadar bekler? En az bir saniye |
| `minimumFetchInterval` | 12 saat | `refresh` sunucuya yeniden sormadan önce değerler ne kadar eski olabilir? |
| `onUnexpectedError` | Yok | `isUnexpected` olan her hatayı alır. Yanlış bir değeri öğrenmenin tek yolu budur |

Çalışamayacak sayılar `ArgumentError` fırlatır. `config.nativeRemoteConfig`, SDK'nın `FirebaseRemoteConfig`'idir;
örneğin custom signal'lar için kullanılır. Onun `setDefaults`'u `value`'yu etkilemez.

## Canlı güncellemeler

İlk `refresh`'ten sonra dinleyin:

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

Biri konsolda yayınladıktan birkaç saniye sonra bir event gelir. Event'te değişen parametrelerin adları vardır ve
`config.value` yeni değerleri zaten almıştır. Canlı güncellemeler `minimumFetchInterval`'ı beklemez.

Neye güvenebilirsiniz, neye güvenemezsiniz:

- Biri dinlerken ve uygulama ön plandayken bir bağlantı vardır. Ön plana dönen uygulama değişikliği o anda
  öğrenir. Bağlantıyı kapatmak için subscription'ı iptal edin. Web'de bağlantı sayfa kapanana kadar açık
  kalır.
- Hata bir event'tir ve stream devam eder. Ama genelde yalnızca web'de hata gelir. Android, iPhone ve Mac'lerde
  plugin SDK'nın hatalarını kaybeder, yani canlı güncellemelerin çalışmadığını hiçbir şey söylemez. Bu yüzden her
  açılışta `refresh` de çağırın.
- Web'de ilk başarılı `refresh`'ten önce event gelmez.
- Windows'ta tek event `unsupportedPlatform` hatasıdır ve stream biter.
- Yeni değerler hemen, bir işin ortasında bile etkin olur. Kullanıcı bir şey yaparken değişmemesi gereken bir değeri
  bir değişkende tutun.

## Platformlar

Android, iOS, macOS, web ve Windows. macOS'ta "Keychain Sharing" capability'si gerekir, yoksa her fetch hata verir.
Firebase'in Linux için plugin'i yoktur: orada daha `Firebase.initializeApp` hata verir.

Remote Config için emülatör yoktur. Testte varsayılan değerleri kullanın ya da değerleri, testte sahtesiyle
değiştirebileceğiniz kendi sınıfınız üzerinden okuyun. `WonzyRemoteConfig`'in `clock`'u yalnızca son fetch'in ne
kadar eski olduğunu söyler.
