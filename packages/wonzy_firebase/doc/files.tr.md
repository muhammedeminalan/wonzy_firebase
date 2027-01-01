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
sınırları orada da koyun.

`storage.dart` ayrı bir import'tur, yani onu kullanmayan uygulamada daha az kod olur. `firebase_storage`
plugin'i ise bu paketi kullanan her uygulamanın bağımlılığıdır.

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

`pause`, `resume` ve `cancel` etkili olup olmadıklarını söyler: küçük bir dosya çoğu zaman onlardan önce biter.
`uploadFile` cihazdaki bir dosyanın yolunu alır, tarayıcıda böyle bir yol yoktur.

Yükleme, açık olan uygulamaya aittir. Uygulama kapatıldıktan sonra sürmez ve Firestore'a yapılan bir yazmanın
aksine cihaz çevrimdışıyken kuyruğa alınmaz.

## Dosya gösterme

```dart
final url = await storage.getDownloadUrl(path);
```

Bu URL'ye sahip olan herkes, giriş yapmamış olsa da ve Security Rules'unuz ne derse desin, dosyayı
okuyabilir. Dokümanlarınızda URL'yi değil yolu saklayın: URL iptal edilebilir, o zaman da çalışmaz olur.

`downloadBytes` dosyanın kendisini indirir ve Security Rules'a uyar. Başka bir `maxBytes` vermezseniz 10
MB'ta durur.

## Listeleme ve silme

```dart
final page = await storage.getPage('users/$userId', limit: 20);
for (final entry in page.dataOrNull?.items ?? const <StorageEntry>[]) {
  print(entry.path);
}
await storage.hardDelete(path);
```

Sonuç, Firestore'dakiyle aynı türde bir sayfadır: bir sonraki için `next`'i `after` olarak verin. `hardDelete`
adını çöp kutusu olmadığı için almıştır. Bir bucket silinen dosyaları birkaç gün saklayabilir, bkz.
[Cloud Storage soft delete](https://cloud.google.com/storage/docs/soft-delete).
