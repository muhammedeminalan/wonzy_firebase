# Dosyalar

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/files.md) | **Türkçe**

```dart
import 'package:firebase_storage/firebase_storage.dart';
import 'package:wonzy_firebase/storage.dart';
```

```dart
final storage = WonzyStorage(
  FirebaseStorage.instance,
  config: const StorageConfig(
    uploadPolicy: StorageUploadPolicy(
      maxBytes: 5 * 1024 * 1024,
      allowedContentTypes: {'image/jpeg', 'image/png'},
    ),
  ),
);
```

Upload policy, bir dosyayı hiçbir şey gönderilmeden reddeder, bu da kullanıcıya zaman kazandırır.
Uygulamanızı kullanmayan biri bu policy'ye takılmaz: bucket'ı yalnızca Security Rules korur, bu yüzden aynı
sınırları orada da koyun. `StorageConfig` verilmezse her dosya yüklenir.

`storage.dart` ayrı bir import'tur, yani onu kullanmayan uygulamada daha az kod olur. `firebase_storage`
plugin'i ise bu paketi kullanan her uygulamanın bağımlılığıdır.

- [Yükleme](#yükleme)
- [Cihazdaki bir dosya](#cihazdaki-bir-dosya)
- [Duraklatma, sürdürme, iptal](#duraklatma-sürdürme-iptal)
- [Dosya gösterme](#dosya-gösterme)
- [Sunucunun bildikleri](#sunucunun-bildikleri)
- [Listeleme ve silme](#listeleme-ve-silme)
- [Ne kadar dener?](#ne-kadar-dener)
- [Kodların anlamı](#kodların-anlamı)

Yol, bucket içindeki tam yoldur, örneğin `users/u1/avatar.jpg`. Boş bir yol, `.`, `..`, `/` ile biten bir
yol ve içinde `//` ya da satır sonu olan bir yol `invalidArgument` ile başarısız olur. Daha uzun bir yolun
içindeki `..` reddedilmez, bu yüzden yolu kullanıcının yazdığı bir metinden oluşturmayın.

## Yükleme

```dart
final upload = storage.uploadBytes(
  'users/$userId/avatar.jpg',
  bytes,
  contentType: 'image/jpeg',
);
upload.states.listen((state) => print('${(state.fraction * 100).round()} %'));

final text = switch (await upload.result) {
  FireSuccess() => 'Saved.',
  FireFailure(:final error) => switch (error.code) {
    StorageErrorCode.tooLarge => 'Please choose a smaller picture.',
    StorageErrorCode.contentTypeNotAllowed => 'Please choose a JPEG or a PNG.',
    StorageErrorCode.cancelled => 'You have stopped it.',
    _ => 'That did not work. Please try again.',
  },
};
```

Yükleme hemen başlar ve bir `StorageUpload` döndürür. Onun `result`'ı bir `StorageResult`'tır, yani
`FireResult<T, StorageError>`'ın kısası, ve bir dokümanınıza yazmanız için dosyanın yolunu taşır. Security
Rules yasaklamıyorsa orada zaten olan bir dosyanın yerine geçer.

Yükleme, açık olan uygulamaya aittir. Bağlantı yoksa [10 dakikaya kadar](#ne-kadar-dener) bekler.
Firestore'a yapılan bir yazmanın aksine, uygulamanın bir sonraki açılışı için saklanmaz.

## Cihazdaki bir dosya

`uploadFile` bir dosyanın yolunu alır ve dosyayı belleğe yüklemez. Tarayıcıda böyle yollar yoktur, bu yüzden
orada `unsupportedPlatform` ile başarısız olur:

```dart
final video = storage.uploadFile(
  'users/$userId/video.mp4',
  localPath: localPath,
  contentType: 'video/mp4',
  cacheControl: 'private, max-age=3600',
  customMetadata: {'clubId': clubId},
);
```

İki çağrı da `cacheControl` (bir indirmenin alacağı header) ve `customMetadata` (dosyayla birlikte saklanan
metinler) alır. `localPath`'te dosya yoksa sonuç `unreadableFile` olur.

## Duraklatma, sürdürme, iptal

```dart
if (await video.pause()) print('Paused.');
if (await video.resume()) print('It goes on.');
if (await video.cancel()) print('Stopped for good.');
```

`false`, yüklemenin bittiği (küçük bir dosyada sık olur) ya da SDK'nın reddettiği anlamına gelir. Etkili
olup olmadığını kesin olarak yalnızca `cancel` söyler: diğer ikisi için `state`'e bakın. `state`, yüklemenin
şu an ne yaptığıdır. `states` ise onunla başlayan ve yüklemeyle birlikte biten bir stream'dir. Yüzdeden
fazlasını göstermek için state üzerinde `switch` kullanın:

```dart
String textOf(StorageUploadState state) => switch (state) {
  StorageUploadRunning(:final bytesTransferred, :final totalBytes) =>
    '$bytesTransferred of $totalBytes bytes',
  StorageUploadPaused() => 'Paused',
  StorageUploadSucceeded(:final path) => 'Saved as $path',
  StorageUploadCancelled() => 'Stopped',
  StorageUploadFailed(:final error) => 'Failed: ${error.code.name}',
};
```

Her `StorageUploadState`'te `bytesTransferred`, `totalBytes`, 0 ile 1 arasında `fraction` ve son üçü için
`true` olan `isFinal` vardır.

## Dosya gösterme

```dart
final url = await storage.getDownloadUrl(path);
```

Bu URL'ye sahip olan herkes, giriş yapmamış olsa da ve Security Rules'unuz ne derse desin, dosyayı
okuyabilir. Dokümanlarınızda URL'yi değil yolu saklayın: URL iptal edilebilir, o zaman da çalışmaz olur.

```dart
final picture = await storage.downloadBytes(path, maxBytes: 2 * 1024 * 1024);
if (picture case FireSuccess(:final data)) print('${data.length} bytes');
```

`downloadBytes` dosyanın kendisini indirir ve Security Rules'a uyar. Başka bir `maxBytes` vermezseniz 10
MiB'ın, yani 10.485.760 byte'ın üstünde `tooLarge` ile başarısız olur. Web'de bucket'ın bir [CORS
ayarına](https://firebase.google.com/docs/storage/web/download-files#cors_configuration) ihtiyacı vardır.

## Sunucunun bildikleri

```dart
final info = await storage.getFileInfo(path);
if (info case FireSuccess(:final data)) {
  print('${data.contentType}, ${data.sizeBytes} bytes, ${data.updatedAt}');
  print(data.customMetadata['clubId']);
}
```

Bir `StorageFileInfo`'da `path`, `sizeBytes`, `contentType`, `cacheControl`, `customMetadata` ve UTC olarak
`createdAt` ile `updatedAt` zamanları vardır. Tip, yükleme sırasında uygulamanın söylediğidir: dosyanın
içine kimse bakmadı.

## Listeleme ve silme

```dart
final page = await storage.getPage('users/$userId', limit: 20);
for (final entry in page.dataOrNull?.items ?? const <StorageEntry>[]) {
  print(entry.path);
}
await storage.hardDelete(path);
```

Sonuç, Firestore'dakiyle aynı türde bir sayfadır: bir `PageResult`. Bir sonraki için `next`'i `after` olarak
verin. Son, yalnızca `next`'in `null` olmasıdır: bir sayfa kısa ya da boş olabilir ve yine de devamı
olabilir. `limit` varsayılan olarak 1000'dir, en fazlası da budur. Bir `StorageEntry`'de `path`, onun son
parçası olan `name` ve `isFolder` vardır. Listede, yolun hemen altındaki dosyalar ve klasörler bulunur. Var
olmayan bir klasör hata vermez, boş bir sayfa döndürür; boş yol da bucket'ın köküdür. Security Rules'unuzda
`rules_version = '2'` olmalı ve `list`'e izin verilmelidir. Listeleme Windows'ta çalışmaz.

`hardDelete` adını çöp kutusu olmadığı için almıştır. Bir bucket silinen dosyaları birkaç gün saklayabilir,
bkz. [Cloud Storage soft delete](https://cloud.google.com/storage/docs/soft-delete).

## Ne kadar dener?

SDK kendi kendine yeniden dener: yükleme ve indirme için yaklaşık 10 dakika, diğer her şey için 2 dakika.
Sonra çağrı `unavailable` ile başarısız olur. Daha az beklemek için bunu ilk çağrıdan önce SDK'ya söyleyin:

```dart
storage.nativeStorage
  ..setMaxUploadRetryTime(const Duration(minutes: 1))
  ..setMaxDownloadRetryTime(const Duration(minutes: 1))
  ..setMaxOperationRetryTime(const Duration(seconds: 10));
```

Her platform böyle yapmaz: Windows hemen `unknown` ile başarısız olur ve bu ayarları yok sayar. iPhone ve
Mac'ler, yalnızca sunucu bulunamadığında yeniden denemez. Web'de `downloadBytes` bağlantı koptuğunda
yinelenmez ve `unknown` der.

`nativeStorage`, burada olmayan her şey için de SDK'nın `FirebaseStorage`'ıdır. Çağrıları
`FirebaseException` fırlatır.

## Kodların anlamı

| Kod | Anlamı |
|---|---|
| `permissionDenied`, `unauthenticated` | Security Rules ya da App Check hayır dedi. `resource` okuyan kurallar, olmayan bir dosya için de böyle cevap verir. `unauthenticated`, kimsenin giriş yapmaması ya da biten bir oturum da olabilir |
| `notFound` | Bu yolda dosya yok |
| `unavailable` | Sunucuya ulaşılamıyor. Windows ve web'de yarıda kesilen bir indirme `unknown` der |
| `cancelled` | Biri `cancel` çağırdı ya da sistem yüklemeyi durdurdu |
| `tooLarge`, `contentTypeNotAllowed` | Policy ya da `maxBytes` dosyayı reddetti |
| `unreadableFile` | `localPath`'te dosya yok |
| `invalidArgument` | Yol doğru olamaz, cursor başka bir klasöre ait, `limit` 1 ile 1000 arasında değil ya da `maxBytes` 0'dan büyük değil |
| `bucketNotFound` | Projenin bucket'ı yok ya da ayarlardaki bucket yok |
| `quotaExceeded` | Bucket'ın kotası doldu |
| `corrupted` | Sunucuya gönderilenden farklı bir şey ulaştı. Dosyayı yeniden yükleyin |
| `unsupportedPlatform` | Platform bunu yapamaz |
| `unknown` | Diğer her şey. `message`'a, hata Firebase'den geldiyse `cause`'a da bakın |

Bir `StorageError`'da `code`, loglarınız için de `message`, `cause` ve `stackTrace` vardır. `isUnexpected`,
bir bug'a ya da yanlış bir kuruluma benzeyenlerde `true`'dur: `invalidArgument`, `bucketNotFound`,
`quotaExceeded`, `corrupted`, `unsupportedPlatform` ve `unknown`. Storage'da `onUnexpectedError` yoktur,
yani bunları çökme raporlama servisinize hatayı ele aldığınız yerde gönderin.
