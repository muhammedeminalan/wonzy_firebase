# cloud_firestore'dan geçiş

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-cloud-firestore.md) | **Türkçe**

`wonzy_firebase`, `cloud_firestore`'u kullanır ve ikisi aynı uygulamada yan yana çalışır. Yani koleksiyonları
teker teker taşıyın. Dokümanlarınız olduğu gibi kalır.

Örneklerde `name` ve `memberCount` alanları olan bir `Club` kullanılıyor.

## 1. Koleksiyonu tanımlayın

Eskiden, `withConverter` ya da map'lerle:

```dart
final db = FirebaseFirestore.instance;
final old = db.collection('clubs');
```

Şimdi,
[generator](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md)
ile:

```dart
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
```

Generator `fire.clubs`'ı yazar. Generator olmadan `CollectionRef` ve `SoftDeleteCollectionRef`, `withConverter`
için elinizde olan fonksiyonları alır, bkz.
[hızlı başlangıç](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#hızlı-başlangıç).

Dart'taki adı Firestore'dakinden farklı olan alanlar için `@FireField(name: 'member_count')` gerekir.

## 2. Soft delete alanını ekleyin

`softDelete: true` kullanmıyorsanız bunu atlayın.

Soft delete'li bir sorgu yalnızca `isDeleted: false` olan dokümanları bulur ve eski dokümanlarınızda bu alan
yoktur. Yeni uygulama yayınlanmadan önce onu bir kez ekleyin. Bunun için soft delete'siz bir koleksiyon kullanın;
orada `isDeleted` diğerleri gibi bir alandır:

```dart
final plain = CollectionRef<String>(
  fire,
  path: 'clubs',
  fromDoc: (doc) => doc.id,
  toMap: (_) => {},
);
final result = await plain.updateAll((f) => [f['isDeleted'].set(false)]);
```

Bilmeniz gereken iki şey:

- Uygulamanın hâlâ kurulu olan eski bir sürümü, bu alan olmadan doküman yazar. Okuyan kodu, böyle bir sürümü artık
  kimse kullanmadığında taşıyın ya da alanı ekleyen bir sunucu fonksiyonu çalıştırın.
- Bunu sonradan çalıştırmayın. Silinmiş bütün dokümanları geri getirir.

## 3. Çağrıları değiştirin

| Önce | Sonra |
|---|---|
| `old.doc(id).get()` | `fire.clubs.get(id)` |
| `old.add(map)` | `fire.clubs.add(club)` |
| `old.doc(id).set(map)` | `fire.clubs.set(id, club)` |
| `old.doc(id).update({'name': 'Go'})` | `fire.clubs.update(id, (c) => [c.name.set('Go')])` |
| `old.doc(id).update({'memberCount': FieldValue.increment(1)})` | `fire.clubs.update(id, (c) => [c.memberCount.increment(1)])` |
| `old.doc(id).delete()` | `fire.clubs.softDelete(id, actorId: userId)` ya da `fire.clubs.hardDelete(id)` |
| `old.doc(id).snapshots()` | `fire.clubs.watch(id)` |
| `old.where('memberCount', isGreaterThan: 10).get()` | `fire.clubs.where((c) => c.memberCount.isGreaterThan(10)).getList()` |
| `old.orderBy('name').snapshots()` | `fire.clubs.orderBy((c) => c.name.ascending()).watchList()` |
| `old.count().get()` | `fire.clubs.count()` |
| `old.orderBy('name').startAfterDocument(last).limit(20).get()` | `fire.clubs.orderBy((c) => c.name.ascending()).getPage(limit: 20, after: page.next)` |
| `db.batch()` ve `batch.commit()` | `fire.runBatch((batch) => fire.clubs.inBatch(batch).hardDelete(id))` |
| `db.runTransaction((t) => t.get(old.doc(id)))` | `fire.runTransaction((t) => fire.clubs.inTransaction(t).get(id))` |

Diğer her şey için SDK elinizin altında: `fire.clubs.nativeReference` onun koleksiyonu, `nativeQuery` ise
sorgusudur.

## 4. try ve catch yerine sonucu kontrol edin

Sunucu hayır dediğinde hiçbir şey exception fırlatmaz. Yani bu çağrıların etrafındaki bir `catch` hiç çalışmaz,
hata sonucun içindedir:

```dart
switch (await fire.clubs.get(id)) {
  case FireSuccess(data: final club?):
    print(club.name);
  case FireSuccess():
    print('There is no such club.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

Yalnızca birine ihtiyacınız varsa `dataOrNull` ve `errorOrNull` daha kısadır.

## 5. Farklı olanlar

- Bir yazma sunucuyu en fazla beş saniye bekler, sonra kuyrukta olduğunu söyler. `cloud_firestore`'un `Future`'ı
  cihaz çevrimdışıyken tamamlanmaz.
- Çevrimdışıyken, cihazda bulunmayan bir doküman için `unavailable` hatası döner. `cloud_firestore` bir
  sorgu için, sanki hiç doküman yokmuş gibi boş liste verir.
- `createdAt` ve `updatedAt` sizin yerinize yazılır. Security Rules'unuz izin verilen alanları listeliyorsa
  bunları, soft delete ile ayrıca `isDeleted`, `deletedAt` ve `deletedBy`'ı ekleyin. `times: FireTimes.none`
  kullanan bir koleksiyonda bu zamanlar yoktur.
- Bütün zaman değerleri UTC `DateTime`'dır, `Timestamp` değil.
- `merge` kullanan `set`'in karşılığı yoktur. `update` bazı alanları değiştirir, `set` hepsinin yerine geçer.
  İhtiyacınız olan yerde SDK'nın batch'inde var:

  ```dart
  await fire.runBatch(
    (batch) => batch.nativeBatch.set(
      fire.clubs.nativeReference.doc(id),
      {'memberCount': FieldValue.increment(1)},
      SetOptions(merge: true),
    ),
  );
  ```

  Böyle bir yazma meta alan almaz, yani `updatedAt` olduğu gibi kalır.
- Bir model `FieldValue.serverTimestamp()` tutamaz. Yeni bir dokümanda kendi sunucu zamanınız için tek bir batch'te
  iki kez yazın: modeli `set` edin, sonra `(c) => [c.joinedAt.serverTimestamp()]` ile `update` edin.
- Bir transaction'ı kendi exception'ınızla durdurursanız sonuç `unknown` hatası olur. Onun yerine, bilmek
  istediğiniz şeyi `reason`'a koyan bir `TransactionAbort` fırlatın.
- Bu paketteki bir ad uygulamanızda da olabilir, örneğin `FieldRef`. Paketi import ettiğiniz yerde onu `hide` ile
  gizleyin ya da import'a prefix verin. Yalnızca modellerin bulunduğu kütüphaneler prefix'siz import ister.
