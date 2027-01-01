# Hatalar

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.md) | **Türkçe**

Bir uygulamanın hesaba katması gereken bir sorun çıktığında hiçbir çağrı exception fırlatmaz; çağrı, içinde
`FirestoreError` olan bir `FireFailure` döndürür. Hâlâ exception fırlatan tek şey koddaki yanlışlardır,
örneğin negatif bir timeout: `ArgumentError` ya da `StateError`.

Örneklerdeki `clubs`,
[README'deki](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#hızlı-başlangıç)
`SoftDeleteCollectionRef<Club>`'dır.

## Kullanıcıya ne gösterilmeli?

`code` bir enum'dur. Minor bir sürüm değer ekleyebilir, bu yüzden `switch`'i `_` ile bitirin. Çoğu uygulamaya az
sayıda metin yeter:

```dart
String textOf(FirestoreError error) => switch (error.code) {
  FirestoreErrorCode.unavailable ||
  FirestoreErrorCode.timeout => 'You seem to be offline.',
  FirestoreErrorCode.permissionDenied => 'You are not allowed to do that.',
  FirestoreErrorCode.unauthenticated => 'Please sign in again.',
  FirestoreErrorCode.notFound => 'This is gone. Somebody may have deleted it.',
  _ => 'Something went wrong. Please try again.',
};
```

`message` kullanıcı için değil, sizin içindir. İngilizcedir ve bir dokümanın yolunu ya da bir değeri,
örneğin `fromDoc`'unuzun okuyamadığı bir adresi içerebilir. Bu yüzden onu hata toplayan bir servise göndermeden
önce düşünün: `code` ve `stackTrace` içinde kullanıcı verisi yoktur.

## Hiçbir hatayı kaçırmayın

Hata veren bir çağrı kodunuzu durdurmaz. Sonucu unutursanız, Security Rules'un bir yazmayı reddettiğini kimse
öğrenmez. Bu yüzden kullanılmayan bir sonuç için analyzer uyarır (`unused_result`):

```dart
final result = await clubs.update(clubId, (f) => [f['name'].set('Chess')]);
if (result case FireFailure(:final error)) show(textOf(error));
```

Bir hata gerçekten önemli değilse bunu belirtin:

```dart
unawaited(clubs.update(clubId, (f) => [f['views'].increment(1)]));
```

Bu rehberlerdeki diğer örnekler kısadır ve sonuçla ne yapılacağını atlar.

## Kodların anlamı

| Kod | Olağan sebep | Ne yapmalı |
|---|---|---|
| `permissionDenied` | Security Rules. Gizli bir doküman döndürebilecek bir sorguda da olur | Rules'u ya da sorguyu düzeltin |
| `unauthenticated` | Oturum sona erdi | Giriş yapın |
| `notFound` | Olmayan bir dokümana `update` | `set` onu oluşturur |
| `alreadyExists` | Doküman zaten var | Başka bir id kullanın |
| `aborted` | Bir transaction başka yazmalara tekrar tekrar yenildi | Sonra deneyin ya da `increment` kullanın |
| `unavailable` | Çevrimdışı ve cihaz cevabı bilmiyor | Çevrimiçi olunca tekrar deneyin |
| `timeout` | Bağlantı yavaş ve cihaz cevabı bilmiyor | Tekrar deneyin |
| `invalidArgument` | Çağrı yanlış | `message`'ı okuyun |
| `failedPrecondition` | Eksik index | `message` içindeki linki izleyin |
| `resourceExhausted` | Ücretsiz kota doldu | Konsola bakın |
| `parse` | Bir doküman modele uymuyor | Aşağıya bakın |
| `abortedByCaller` | Sizin `TransactionAbort`'unuz | Ona verdiğiniz şey `reason` içinde |
| `cancelled`, `unknown` | Diğer her şey | `cause`'a bakın |

Okumalar, `FireConfig.retry`'ın dediği gibi kendiliğinden tekrar denenir. Yazmalar tekrar denenmez: cevabı
kaybolan bir yazma iki kez uygulanmış olurdu.

## Beklenmeyenleri raporlama

Çevrimdışı olmak normaldir. Eksik index bir bug'dır. `onUnexpectedError` yalnızca ikinci tür için çağrılır:

```dart
final fire = WonzyFire(
  firestore,
  config: FireConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

## Eksik index

Firestore, birden fazla alandaki filtre ve sıralamalar için index ister. Soft delete kullanan bir koleksiyonda
gördüğünüzden bir alan fazla vardır: `isDeleted`. Yani bu sorgu `isDeleted` ve `name` üzerinde bir index ister:

```dart
final result = await clubs.orderBy((f) => f['name'].ascending()).getList();
if (result case FireFailure(:final error)) print(error.message);
```

Mesajda index'i oluşturan bir link vardır. Index'i `firestore.indexes.json`'a da koyun, yoksa bir sonraki
Firebase projesinde eksik kalır. `firebase firestore:indexes` komutu projede olanları yazar.

Emülatör index istemez, bu yüzden eksik olanı size söylemez.

Filtre varsa `sum` ve `average` da index ister ve soft delete bir filtredir: `members` toplamı, `isDeleted` ve
`members` üzerinde bir index ister.

Bir [collection group](https://firebase.google.com/docs/firestore/query-data/queries#collection-group-query)
her filtre ve sıralama için index ister, tek bir alanda bile.

## Modele uymayan doküman

`fromDoc` exception fırlatırsa okuma `parse` ile hata verir. Hangi doküman olduğunu `path` söyler:

```dart
final result = await clubs.getList();
if (result case FireFailure(:final error)
    when error.code == FirestoreErrorCode.parse) {
  report(error, error.stackTrace);
}
```

Tek bir yanlış doküman bütün listeyi hataya düşürür. Yoksa uygulamanız eksik bir liste gösterirdi ve bunu kimse
bilmezdi. Eski dokümanlar varken yeni alanlara varsayılan değer verin.

Okunabilenleri yine de göstermek için dokümanları olduğu gibi okuyun ve modelleri kendiniz oluşturun. Bu, aynı
yola sahip ve her tür dokümanı kabul eden bir koleksiyondur:

```dart
final raw = SoftDeleteCollectionRef<FireDoc>(
  fire,
  path: 'clubs',
  fromDoc: (doc) => doc,
  toMap: (doc) => doc.data,
);

final docs = (await raw.getList()).dataOrNull ?? [];
final readable = <Club>[];
for (final doc in docs) {
  try {
    readable.add(Club.fromDoc(doc));
  } on Object catch (error) {
    print('${doc.path} does not fit: $error');
  }
}
```
