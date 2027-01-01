# wonzy_firebase_core

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_core/README.md) | **Türkçe**

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
paketlerinin ortak kullandığı sonuç ve hata tipleri. Saf Dart'tır, içinde Firebase plugin'i yoktur. Bu
sayede tek bir Firebase ürünü isteyen uygulama diğerlerini kurmaz.

**Bu paketi sizin eklemeniz gerekmez.** Her paket kullandığı tipleri kendisi export eder:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';
```

**Bu sayfada:**
[İçinde ne var?](#içinde-ne-var) ·
[Sonucu okuma](#sonucu-okuma) ·
[Her hatanın söyledikleri](#her-hatanın-söyledikleri) ·
[Listenin bir sayfası](#listenin-bir-sayfası) ·
[Yan paket yazmak](#yan-paket-yazmak)

## İçinde ne var?

| Tip | Ne işe yarar |
|---|---|
| `FireResult<T, E>` | Veri taşıyan bir `FireSuccess` ya da hata taşıyan bir `FireFailure`. Çağrılar exception fırlatmak yerine bunu döndürür |
| `FireError` | Her hatanın söylediği şeyler: SDK'nın mesajı, orijinal exception ve bunun bir bug olup olmadığı |
| `PageResult<T>`, `PageCursor` | Uzun bir listenin bir parçası ve sonraki parçanın nereden başladığı |

```dart
switch (result) {
  case FireSuccess(:final data):
    print('There are $data clubs.');
  case FireFailure(:final error):
    print('That did not work (${error.code.name}): ${error.message}');
}
```

## Sonucu okuma

Yukarıdaki gibi bir `switch` iki durumu da ele alır, biri eksikse analyzer bunu söyler. Çoğu zaman daha azı yeter:

```dart
if (!result.isSuccess) print('That did not work.');
final count = result.dataOrNull ?? 0;
final code = result.errorOrNull?.code;
```

| `FireResult` üyesi | Ne döndürür? |
|---|---|
| `isSuccess` | Başarılı olup olmadığını |
| `dataOrNull` | Veriyi, bir hatadan sonra `null`. Verinin kendisi de `null` olabilir: var olmayan bir doküman bir başarıdır. İkisini ayırmak için `isSuccess` ya da `switch` kullanın |
| `errorOrNull` | Hatayı, başarıdan sonra `null` |
| `fold` | İki durumdan birinden oluşturulan tek bir değeri |
| `map` | Aynı sonucu başka bir veriyle. Hata olduğu gibi kalır |
| `flatMap` | Aynısını, kendisi de aynı hata tipiyle başarısız olabilen bir sonraki adım için |

```dart
final text = result.fold(
  onSuccess: (clubs) => '$clubs clubs',
  onFailure: (error) => 'No clubs: ${error.code.name}',
);
final isLarge = result.map((clubs) => clubs > 100);
final perTown = result.flatMap(divideByTowns);
```

Fonksiyonlarınızın fırlattığı şey yakalanmaz. `flatMap`, `FireResultChaining` extension'ındadır, bu yüzden
kullanıldığı dosyada paketin import'u olmalıdır. `FireSuccess`'te `data`, `FireFailure`'da `error` vardır.
Tipleri aynı, verisi eşit olan iki başarı eşittir. Bu yüzden testte tipleri yazın: `const FireSuccess<int,
ClubError>(3)`. Liste için `dataOrNull`'u karşılaştırın.

Her paketin kendi sonuçları için kısa bir adı vardır, örneğin `FireResult<T, FirestoreError>` için
`FirestoreResult<T>`.

## Her hatanın söyledikleri

| `FireError` üyesi | Ne döndürür? |
|---|---|
| `message` | SDK'dan ya da paketten gelen bir metni, ya da `null`. Loglar içindir: çevrilmez, içinde bir yol ya da adres olabilir |
| `cause` | SDK'nın ya da sizin bir fonksiyonunuzun fırlattığı şeyi; sorunu paketin kendisi bulduysa `null`. İçinde bir kullanıcının verisi olabilir |
| `stackTrace` | Onun fırlatıldığı yeri |
| `isUnexpected` | Bug'a benzeyen şeyler için `true`. Çevrimdışı olmak gibi normal kullanımda olanlar için `false`. İlkini çökme raporlarınıza gönderin. SDK ikisini ayırmıyorsa `true` olur |

Her ürünün hatası buna bir `code` ekler: `switch` ile ayırabileceğiniz bir enum. `switch`'i `_` ile bitirin, çünkü bir
minor sürüm yeni kodlar ekleyebilir.

## Listenin bir sayfası

| `PageResult` üyesi | Ne döndürür? |
|---|---|
| `items` | Öğeleri, listenin sırasıyla |
| `next` | Sonraki sayfa için bir `PageCursor`, son sayfadan sonra `null`. Onu aynı çağrıya yeniden verin, ama yalnızca varsa: `null` ilk sayfayı okur |
| `hasMore` | Başka sayfa olup olmadığını |
| `isFromCache` | Sunucunun cevap vermediğini. Bazı öğeler eksik olabilir |

Bir test kendisi sayfa oluşturabilir: `PageResult(items: ['Chess'])`.

## Yan paket yazmak

`FireError`'ı `code` adında bir enum'la extend edin ve hata verebilecek her çağrıdan `FireResult`
döndürün. `wonzy_firebase`'e değil bu pakete bağımlı olun: her bağımlılık kendi native kodunu bütün
uygulamalara taşır.

```dart
enum ClubErrorCode { offline }

final class ClubError extends FireError {
  const ClubError(this.code, {this.message, this.cause, this.stackTrace});

  final ClubErrorCode code;

  @override
  final String? message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => false;
}

FireResult<int, ClubError> countClubs({required bool isOnline}) => isOnline
    ? const FireSuccess(3)
    : const FireFailure(
        ClubError(ClubErrorCode.offline, message: 'There is no network.'),
      );
```

Sayfalarınızın cursor'ı `PageCursor`'ı extend eder ve sonraki çağrının ihtiyaç duyduğu şeyi tutar:

```dart
final class ClubCursor extends PageCursor {
  const ClubCursor(this.lastName);

  final String lastName;
}
```

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
