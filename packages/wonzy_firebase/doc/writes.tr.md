# Yazma

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.md) | **Türkçe**

Yazmanın bütün yolları: oluşturma, değiştirme, silme, aynı anda birçok doküman ve var olana bağlı bir
değişiklik. Bir yazma, sunucunun onu alıp almadığını söyleyen bir receipt döndürür.

- [Oluşturma](#oluşturma)
- [Bazı alanları değiştirme](#bazı-alanları-değiştirme)
- [Bütün değişiklikler](#bütün-değişiklikler)
- [Silme](#silme)
- [Receipt](#receipt)
- [Bütün bir sorgu](#bütün-bir-sorgu)
- [Birden fazla yazma birlikte](#birden-fazla-yazma-birlikte)
- [Önce oku, sonra yaz](#önce-oku-sonra-yaz)
- [Başarısız olursa](#başarısız-olursa)

Örneklerdeki `fire.clubs`,
[Modeller ve koleksiyonlar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.tr.md#örneklerin-modeli)
rehberindeki koleksiyondur. Elle yazılan bir koleksiyonda `c.name` yerine `f['name']` yazılır.

## Oluşturma

`add` id'yi kendi üretir, `set` sizinkini alır:

```dart
final added = await fire.clubs.add(
  const Club(name: 'Chess club', tags: ['youth']),
);
if (added case FireSuccess(:final data)) print('The id is ${data.id}.');
```

```dart
await fire.clubs.set('go', const Club(name: 'Go club'));
```

Modelin `id`'si yazılmaz. `createdAt` ve `updatedAt` sunucunun zamanıdır.

`set` var olan bir dokümanın yerine geçer: modelde olmayan alanlar gider, iki zaman da baştan başlar, soft
delete de geri alınır. Bir dokümanı değiştirmek için `update` kullanın.

Başka bir şey id'ye önceden ihtiyaç duyuyorsa, örneğin bir resmin yolu, bir tane isteyin. Ücretsizdir ve
çevrimdışıyken de çalışır:

```dart
final id = fire.clubs.newId();
final picture = 'clubs/$id/picture.jpg';
await fire.clubs.set(id, const Club(name: 'Rowing club'));
```

## Bazı alanları değiştirme

```dart
final result = await fire.clubs.update(
  clubId,
  (c) => [
    c.name.set('Chess and Go'),
    c.memberCount.increment(1),
    c.tags.arrayUnion(['go']),
    c.address.city.set('Ankara'),
  ],
);
```

Yalnızca bu alanlar ve `updatedAt` gönderilir. Ya hepsi uygulanır ya hiçbiri. `update` asla doküman
oluşturmaz: doküman yoksa `notFound` ile başarısız olur. Boş bir liste ve aynı alanın iki değişikliği
`invalidArgument` ile başarısız olur.

## Bütün değişiklikler

| Değişiklik | Ne için? | Sunucu ne yapar? |
|---|---|---|
| `c.name.set('Go')` | Her alan; id ve sizin yerinize yazılan alanlar hariç | Değeri değiştirir. Önce modelin sınırları kontrol edilir |
| `c.rating.delete()` | Aynı alanlar | Alanı kaldırır. Doküman sonrasında da modele uymalıdır |
| `c.memberCount.increment(1)` | `int`, `double`, `num` | Sayıya ekler. Olmayan bir sayı 0 sayılır. Çıkarmak için `-1` verin |
| `c.tags.arrayUnion(['go'])` | `List`, `Set` | Listede henüz olmayan öğeleri ekler |
| `c.tags.arrayRemove(['youth'])` | `List`, `Set` | Öğeleri, geçtikleri her yerden çıkarır |
| `c.openedAt.serverTimestamp()` | `DateTime` | Sunucunun değişikliği uyguladığı zamanı yazar |

`increment`, `arrayUnion` ve `arrayRemove` başkasının hiçbir değişikliğini kaybetmez ve çevrimdışıyken de
çalışır. Bir değeri okuyup geri yazmak yerine bunları tercih edin. Ama sonucu yalnızca sunucu bilir, bu
yüzden modelin `@Min` gibi sınırları kontrol edilmez. Bir sayının 0'ın altına düşmemesi gerekiyorsa bir
[transaction](#önce-oku-sonra-yaz) ya da Security Rules kullanın.

```dart
await fire.clubs.update(
  clubId,
  (c) => [
    c.rating.delete(),
    c.tags.arrayRemove(['youth']),
    c.openedAt.serverTimestamp(),
    c.address.set(const Address(city: 'Izmir', street: 'Main Street')),
  ],
);
```

`c.address.city.set(...)` var olan bir adres ister. Yoksa doküman yalnızca şehri olan bir adres alır, bu da
modele uymayabilir. O zaman yukarıdaki gibi bütün `c.address`'i yazın.

## Silme

```dart
await fire.clubs.softDelete(clubId, actorId: userId);
await fire.clubs.restore(clubId);
await fire.clubs.hardDelete(clubId); // For good.
```

`softDelete` ve `restore`, soft delete kullanan bir koleksiyonda vardır: [Soft
delete](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.tr.md)
rehberi bunları ve `changes`'in aynı anda başka alanları nasıl yazdığını anlatıyor. `hardDelete` her
koleksiyonda var. Böyle bir doküman olmadığında da başarılı olur. Altındaki koleksiyonların dokümanları
kalır.

## Receipt

Hemen reddedilmeyen her yazma bir `WriteReceipt` döndürür:

```dart
final saved = await fire.clubs.update(clubId, (c) => [c.name.set('Go')]);
if (saved case FireSuccess(:final data)) {
  print(data.isConfirmed ? 'Saved.' : 'Saved on this device.');
  final answer = await data.settled;
  if (!answer.isSuccess) print('The server did not accept it.');
}
```

| Özellik | Ne söyler? |
|---|---|
| `status` | `WriteStatus.confirmed`: yazma sunucuda. `WriteStatus.queued`: cihaz onu saklıyor ve sonra gönderecek |
| `isConfirmed` | Aynısı, `bool` olarak |
| `settled` | Sunucunun kesin cevabı. Çevrimdışıyken bekler, bu yüzden bir ekranı onun için bekletmeyin |

`add`, içinde `id` de olan bir `AddReceipt` döndürür. Bütün bir sorguya yazmak, içinde `count` da olan bir
`BulkReceipt` döndürür. Kullanıcıya ne söyleneceği
[Çevrimdışı yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.tr.md)
rehberinde.

## Bütün bir sorgu

```dart
final renamed = await fire.clubs
    .where((c) => c.address.city.isEqualTo('Smyrna'))
    .updateAll((c) => [c.address.city.set('Izmir')]);
switch (renamed) {
  case FireSuccess(:final data):
    print('${data.count} clubs changed.');
  case FireFailure(:final error):
    print('Stopped after ${error.writtenCount ?? 0} clubs.');
}
```

| Çağrı | Nerede? | Ne yapar? |
|---|---|---|
| `updateAll` | Her sorguda | Her dokümanda aynı değişiklikleri yapar |
| `hardDeleteAll` | Her sorguda | Her dokümanı kalıcı olarak siler |
| `softDeleteAll` | Soft delete'li bir sorguda | Her dokümanı çöp kutusuna taşır |
| `restoreAll` | `onlyDeleted()` üzerinde | Her dokümanı geri getirir |

```dart
final empty = fire.clubs.where((c) => c.memberCount.isEqualTo(0));
final trashed = await empty.softDeleteAll(actorId: userId);
final restored = await fire.clubs.onlyDeleted().restoreAll();
final gone = await empty.hardDeleteAll();
```

Dokümanları sunucuda bulurlar ve 500'lük gruplar halinde yazarlar. Bu tek bir transaction değildir:
ortasında başarısız olursa önceki gruplar kalır, kaç doküman yazıldığını hatanın `writtenCount`'u söyler.
Çevrimdışıyken başarısız olur ve hiçbir şey yazmaz. Bitene kadar uygulamanın açık kalması gerekir, bu yüzden
binlerce doküman için bir sunucu kullanın.

## Birden fazla yazma birlikte

Bir batch ya bütün olarak uygulanır ya da hiç:

```dart
final sent = await fire.runBatch((batch) {
  final clubs = fire.clubs.inBatch(batch);
  final newId = clubs.add(const Club(name: 'Chess club'));
  fire
      .clubPosts(clubId: newId)
      .inBatch(batch)
      .set('hello', const ClubPost(slug: 'hello', title: 'Welcome'));
  clubs.softDelete(clubId, actorId: userId);
});
```

`inBatch` bir koleksiyona aynı yazmaları verir: `add`, `set`, `update`, `hardDelete`, soft delete varsa
`softDelete` ve `restore` de. Batch içinde bunlar beklenecek bir şey döndürmez, yalnızca `add` yeni id'yi
döndürür. `runBatch`'in sonucu hepsi için tek bir receipt'tir.

Bir batch, bir ya da birkaç koleksiyonun en fazla 500 yazmasını alır. Biri geçersizse ya da fonksiyon
exception fırlatırsa hiçbir şey gönderilmez. Çevrimdışıyken batch bütün olarak kuyruğa girer. Fonksiyon
`async` olamaz.

Bu pakette olmayan bir yazma için, örneğin merge yapan bir yazma için, SDK'nın batch'ini kullanın:

```dart
final counted = await fire.runBatch((batch) {
  batch.nativeBatch.set(
    fire.nativeFirestore.doc('counters/clubs'),
    {'visits': FieldValue.increment(1)},
    SetOptions(merge: true),
  );
});
```

Onu kendiniz commit etmeyin. Onunla yapılan yazmalar zaman alanlarını doldurmaz ve 500 sınırına dahil
edilmez.

## Önce oku, sonra yaz

Yeni değer eskisine bağlıysa bir transaction kullanın. Bu sırada başkası dokümanı değiştirirse yeniden
çalışır:

```dart
enum JoinProblem { noSuchClub, isFull }
```

```dart
final joined = await fire.runTransaction((transaction) async {
  final clubs = fire.clubs.inTransaction(transaction);
  final club = await clubs.get(clubId);
  if (club == null) throw const TransactionAbort(JoinProblem.noSuchClub);
  if (club.memberCount >= 30) {
    throw const TransactionAbort(JoinProblem.isFull);
  }
  clubs.update(clubId, (c) => [c.memberCount.set(club.memberCount + 1)]);
  return club.memberCount + 1;
}, maxAttempts: 3);

final text = switch (joined) {
  FireSuccess(:final data) => 'You are member number $data.',
  FireFailure(:final error) => switch (error.reason) {
    JoinProblem.noSuchClub => 'This club is gone.',
    JoinProblem.isFull => 'This club is full.',
    _ => 'Please try again.',
  },
};
```

- `inTransaction` bir koleksiyona `get`'i ve batch'teki yazmaların aynısını verir. Soft delete varsa `get`,
  `includeDeleted: true` alır.
- Fonksiyonun döndürdüğü şey, sonucun verisidir.
- Bütün okumalar ilk yazmadan önce gelir. Tersi `StateError` fırlatır.
- Fonksiyon en fazla `maxAttempts` kez çalışabilir, varsayılan 5. Bu yüzden veritabanından başka hiçbir şeyi
  değiştirmemelidir: ne uygulamadaki bir sayacı ne de ekrandaki bir mesajı.
- `TransactionAbort` onu durdurur. Hiçbir şey yazılmaz, kod `abortedByCaller` olur ve `reason` sizin
  verdiğinizdir.
- Sunucuya ihtiyacı var. Çevrimdışıyken başarısız olur. `timeout`'tan sonra yine de uygulanmış olabilir, bu
  yüzden dokümanı `ReadPolicy.serverOnly` ile yeniden okuyun.

`transaction.nativeTransaction`, bu pakette olmayan bir okuma ya da yazma için SDK'nın transaction'ıdır.

## Başarısız olursa

| Kod | Neden? |
|---|---|
| `permissionDenied`, `unauthenticated` | Security Rules hayır dedi |
| `notFound` | Var olmayan bir dokümanda `update`, `softDelete` ya da `restore`. Çevrimdışıyken bunu sonradan `settled` söyler. Dokümanın olmadığını önceden okumuş bir transaction'da `invalidArgument` olur |
| `invalidArgument` | Yazma çalışamaz: modelin bir sınırı, bir alanın iki değişikliği, id'nin ya da sizin yerinize yazılan bir alanın değişikliği, boş bir `actorId`, bir batch'te 500'den fazla yazma. Hiçbir şey gönderilmedi, nedenini `message` söyler |
| `abortedByCaller` | Sizin `TransactionAbort`'unuz |
| `aborted` | Bir transaction her seferinde başka yazmalara yenildi |
| `unavailable`, `timeout` | Sunucu olmadan bir transaction ya da bütün bir sorguya yazma. Tekil yazmalar ve batch'ler bunun yerine kuyruğa girer |

Bu paket bir yazmayı asla tekrarlamaz, çünkü iki kez uygulanabilirdi. Bütün kodlar
[Hatalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md#kodların-anlamı)
rehberinde.

İmzalarda `CollectionWrites` ve `SoftDeleteWrites` batch içindeki bir koleksiyon, `TransactionCollection` ve
`SoftDeleteTransactionCollection` transaction içindeki bir koleksiyondur. `runBatch`'in fonksiyonu bir
`FireBatch`, `runTransaction`'ınki bir `FireTransaction` alır. Bir değişiklik `FieldChange`'dir.
`increment`, `arrayUnion`, `arrayRemove` ve `serverTimestamp` extension'dır: `IntFieldChanges`,
`NumberFieldChanges`, `ListFieldChanges` ve `TimeFieldChanges`. Bu yüzden onları kullanan bir dosya,
paketten başka hiçbir ad kullanmasa bile bu paketin import'una ihtiyaç duyar.
