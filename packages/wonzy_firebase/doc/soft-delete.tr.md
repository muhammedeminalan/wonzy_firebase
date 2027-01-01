# Soft delete

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.md) | **Türkçe**

Soft delete ile silinen bir doküman Firestore'da kalır ve uygulamanızda görünmez olur. Böylece kullanıcı bunu geri
alabilir, siz de kimin ne zaman sildiğini görebilirsiniz.

Örneklerdeki `clubs`,
[README'deki](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#hızlı-başlangıç)
`SoftDeleteCollectionRef<Club>`'dır.

## Ne yazılır?

| Çağrı | `isDeleted` | `deletedAt` | `deletedBy` | `updatedAt` |
|---|---|---|---|---|
| `add`, `set` | `false` | `null` | `null` | Sunucu zamanı |
| `softDelete` | `true` | Sunucu zamanı | `actorId` | Sunucu zamanı |
| `restore` | `false` | `null` | `null` | Sunucu zamanı |
| `hardDelete` | Doküman artık yok | | | |

`FireConfig` içindeki `MetaFields` alanlara başka adlar verir.

## Silme ve geri alma

```dart
await clubs.softDelete(clubId, actorId: userId);
await clubs.restore(clubId);
```

İki kez silmek başarı sayılır. Doküman yoksa `notFound` döner.

İkisi de aynı yazmada başka alanları değiştirebilir. Böylece Security Rules tek bir değişiklik görür ve kimse işin
yarısını görmez:

```dart
await clubs.softDelete(
  clubId,
  actorId: userId,
  changes: (f) => [f['reason'].set('It has no members.')],
);
```

## Neler gizlenir?

`get`, `watch`, sorgular, sayfalar ve aggregate'ler soft delete ile silinen dokümanları dışarıda bırakır. İhtiyaç
duyduğunuzda onları isteyin:

```dart
final club = await clubs.get(clubId, includeDeleted: true);
final all = await clubs.includeDeleted().getList();
final trash = await clubs.onlyDeleted().getList();
```

`restore` ve `hardDelete`, doküman gizli olsun olmasın id ile çalışır.

## Çöp kutusunu boşaltma

```dart
final monthAgo = DateTime.now().subtract(const Duration(days: 30));
final old = clubs.onlyDeleted().where(
  (f) => f['deletedAt'].isLessThan(monthAgo),
);
final result = await old.hardDeleteAll();
print('${result.dataOrNull?.count} clubs are gone for good.');
```

Bu, `isDeleted` ve `deletedAt` üzerinde bir index ister ve her doküman için bir okuma, bir silme tutar. Büyük bir
koleksiyon için bunu sunucuda yapın, örneğin `deletedAt` üzerinde bir
[TTL policy](https://firebase.google.com/docs/firestore/ttl) ile. Policy'ye 30 gün gibi bir expiration offset
verin. O olmadan çöp kutusundaki her dokümanı kısa sürede siler ve kimse geri getiremez.

Silinen bir dokümanın altındaki koleksiyonlarda bulunan dokümanlar `softDelete` ile de `hardDelete` ile de kalır.
Onları kimsenin bulmaması gerekiyorsa onları da silin.

## Eski dokümanlar

Bir sorgu `isDeleted` alanı olmayan dokümanı asla bulmaz, çünkü Firestore filtrelenen alanı olmayan dokümanları
dışarıda bırakır. Bu yüzden soft delete kullanmadan önce alanı bir kez ekleyin. Bunun için soft delete'siz bir
koleksiyon kullanın; orada `isDeleted` diğerleri gibi bir alandır:

```dart
final plain = CollectionRef<Club>(
  fire,
  path: 'clubs',
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
);
final result = await plain.updateAll((f) => [f['isDeleted'].set(false)]);
```

Bunu sonradan çalıştırmayın: silinmiş bütün dokümanları geri getirir.

## Ne yapmaz?

- Firestore soft delete'i bilmez. Başka bir istemci ya da uygulamanızın eski bir sürümü dokümanları görür. Security
  Rules'unuzun onları gizlemesi ve `delete`'i yasaklaması gerekir.
  [Generator](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md#security-rules)
  alanların adlarını rules'unuza yazar ve onları koruyan bir örnek verir.
- Her sorguda bir alan daha vardır: `isDeleted`. Yani başka bir alanı sıralayan, karşılaştıran ya da toplayan bir
  sorgu, tek koşulu bu olsa bile index ister. Bkz.
  [Hatalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md#eksik-index).
- Kullanıcı adı gibi benzersiz bir değer, doküman var olduğu sürece kullanımda sayılır.
- Gizlilik yasaları anlamında bir silme değildir. Kullanıcı, verilerinin silinmesini istediğinde
  `hardDelete` kullanın.
