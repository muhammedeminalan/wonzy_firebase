# Sorgular

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.md) | **Türkçe**

Okumanın bütün yolları: tek bir doküman, liste, sayfalar, stream, widget ve sayı. Her biri bir `FireResult`
döndürür. Cihaz çevrimdışı olduğunda ya da sunucu hayır dediğinde hiçbiri exception fırlatmaz.

- [Tek doküman](#tek-doküman)
- [Filtreler](#filtreler)
- [Filtreleri birleştirme](#filtreleri-birleştirme)
- [Sıralama](#sıralama)
- [Limit](#limit)
- [Liste](#liste)
- [Sayfalar](#sayfalar)
- [Dinleme](#dinleme)
- [Widget](#widget)
- [Büyüyen liste](#büyüyen-liste)
- [Sayma ve toplama](#sayma-ve-toplama)
- [Aynı addaki bütün koleksiyonlar](#aynı-addaki-bütün-koleksiyonlar)
- [Sunucu mu, cache mi?](#sunucu-mu-cache-mi)
- [Başarısız olursa](#başarısız-olursa)

Örneklerdeki `fire.clubs`, [Modeller ve
koleksiyonlar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.tr.md#örneklerin-modeli)
rehberindeki koleksiyondur. Elle yazılan bir koleksiyonda `c.name` yerine `f['name']` yazılır.
`fire.clubs`'ta soft delete var, bu yüzden buradaki her şey silinen dokümanları dışarıda bırakır. [Soft
delete](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.tr.md#neler-gizlenir)
rehberindeki `includeDeleted()` ve `onlyDeleted()` ile onları da okuyabilirsiniz.

## Tek doküman

```dart
switch (await fire.clubs.get(clubId)) {
  case FireSuccess(data: final club?):
    print(club.name);
  case FireSuccess():
    print('There is no such club.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

Doküman yoksa sonuç bir hata değil, `null` taşıyan bir başarıdır. Soft delete ile silinmiş bir doküman için
de öyledir. Cihaz çevrimdışıysa ve dokümanı bilmiyorsa sonuç `unavailable` ile, yavaş bir bağlantıda
`timeout` ile bir hatadır, çünkü dokümanın var olup olmadığını kimse bilmiyor.

`watch` aynı sonuçları şimdi ve her değişiklikten sonra verir:

```dart
final subscription = fire.clubs.watch(clubId).listen((result) {
  print(result.dataOrNull?.memberCount);
});
```

Ekran kapandığında aboneliği iptal edin. Tek bir doküman için aynı anda yapılan iki `get` bir okumaya mal
olur, `ReadPolicy.serverOnly` hariç.

## Filtreler

`where`, modelin alanlarını alan ve bir koşul döndüren bir fonksiyon alır:

```dart
final big = fire.clubs.where((c) => c.memberCount.isGreaterThan(100));
```

Siz `getList` gibi bir şey çağırana kadar sorgu hiçbir şey okumaz. Sorgu değişmez de: her metot yeni bir
sorgu döndürür. Yani `big`'i saklayıp üzerine ekleyebilirsiniz.

| Koşul | Hangi dokümanları bulur? Alanı… |
|---|---|
| `c.sport.isEqualTo(Sport.chess)` | Eşit olanları. `isEqualTo(null)`, alanı `null` olanları bulur, alanı hiç olmayanları bulmaz |
| `c.sport.isNotEqualTo(Sport.chess)` | Var olan, `null` olmayan ve eşit olmayanları |
| `c.memberCount.isLessThan(10)` | Küçük olanları |
| `c.memberCount.isLessThanOrEqualTo(10)` | Küçük ya da eşit olanları |
| `c.memberCount.isGreaterThan(10)` | Büyük olanları |
| `c.memberCount.isGreaterThanOrEqualTo(10)` | Büyük ya da eşit olanları |
| `c.sport.isIn([Sport.chess, Sport.football])` | Verilen değerlerden (en az 1, en çok 30 tane) biri olanları |
| `c.sport.isNotIn([Sport.chess])` | Var olan, `null` olmayan ve verilen değerlerin (en az 1, en çok 10 tane) hiçbiri olmayanları |
| `c.tags.contains('youth')` | Bu öğeyi içeren bir liste olanları |
| `c.tags.containsAny(['youth', 'beginners'])` | Verilen öğelerden (en az 1, en çok 30 tane) en az birini içeren bir liste olanları |

Uygun olan her alanla çalışırlar: `c.address.city` gibi bir map'in alanlarıyla ve her modelde adı
`documentId` olan id ile de:

```dart
final inIzmir = fire.clubs.where((c) => c.address.city.isEqualTo('Izmir'));
final some = fire.clubs.where((c) => c.documentId.isIn([clubId, 'go']));
```

## Filtreleri birleştirme

`&` iki koşulu da ister, `|` en az birini. `where`'i iki kez çağırmak `&` ile aynıdır:

```dart
final popular = fire.clubs.where(
  (c) =>
      c.sport.isEqualTo(Sport.chess) &
      (c.memberCount.isGreaterThan(100) | c.tags.contains('official')),
);
```

`|`'yi yukarıdaki gibi paranteze alın, çünkü `&` operatörünün önceliği daha yüksektir. Firestore'un üç
sınırı:

- Karşılaştıran bir koşul aynı zamanda alanına göre sıralar. Bu yüzden `popular`, etiketi olsa bile
  `member_count` alanı olmayan bir kulübü bulmaz.
- Her `&` çarpılıp açıldıktan sonra bir sorguda en fazla 30 seçenek olabilir. `isIn` ve `containsAny`'nin
  her değeri bir seçenek sayılır.
- Birkaç alandaki koşullar bir
  [index](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md#eksik-index)
  gerektirebilir. Soft delete varsa `isDeleted` her zaman bunlardan biridir. Yani başka tek bir alanı
  karşılaştırmak, ona göre sıralamak ya da onu toplamak da bir index ister.

## Sıralama

```dart
final sorted = fire.clubs
    .orderBy((c) => c.memberCount.descending())
    .orderBy((c) => c.name.ascending());
```

İkinci sıralama yalnızca üye sayısı aynı olan kulüpler arasında geçerlidir. Alanı olmayan dokümanlar
dışarıda kalır.

Bir sıralama, listenin nerede başlayıp nerede biteceğini de söyleyebilir:

```dart
final withIz = fire.clubs.orderBy(
  (c) => c.name.ascending(startAt: 'Iz', endAt: 'Iz\uf8ff'),
);
```

| Sınır | Liste |
|---|---|
| `startAt` | Bu değerle başlar |
| `startAfter` | Hemen ondan sonra başlar |
| `endAt` | Bu değerle biter |
| `endBefore` | Hemen ondan önce biter |

`ascending` ve `descending` ikisi de bunları alır. `descending`'de liste büyük değerden başlar. Bir
sıralamanın sınırı, ancak ondan önceki her sıralamada aynı sınır varsa olabilir. Bir listeyi parça parça
okumak için bunun yerine [sayfaları](#sayfalar) kullanın: onlar değerleri eşit olan dokümanları kaybetmez.

## Limit

```dart
final top = fire.clubs.orderBy((c) => c.rating.descending()).limit(3);
final last = fire.clubs.orderBy((c) => c.name.ascending()).limitToLast(3);
```

`limit` ilk dokümanları, `limitToLast` aynı sırada son dokümanları tutar. `limitToLast` bir `orderBy` ister.
İkisinden en son çağrılan geçerlidir.

## Liste

```dart
final result = await big.getList();
for (final club in result.dataOrNull ?? const <Club>[]) {
  print('${club.name}: ${club.memberCount}');
}
```

Uyan her dokümanı okur, bu yüzden koleksiyon büyüyebiliyorsa bir limit verin. Modele uymayan tek bir doküman
bütün listenin `parse` ile başarısız olmasına yol açar.

## Sayfalar

```dart
final byName = fire.clubs.orderBy((c) => c.name.ascending());

PageCursor? next;
do {
  final page = await byName.getPage(limit: 20, after: next);
  if (page case FireSuccess(:final data)) show(data.items);
  next = page.dataOrNull?.next;
} while (next != null);
```

| `PageResult` özelliği | Ne söyler? |
|---|---|
| `items` | Bu sayfanın dokümanları |
| `next` | Sonraki sayfa için `PageCursor`, son sayfadan sonra `null` |
| `hasMore` | Sonraki bir sayfa olup olmadığı |
| `isFromCache` | Sunucu cevap vermedi, cache de bütün dokümanları bilmiyor olabilir |

Bir `PageCursor` kendi sorgusuna aittir: başka bir sıralama ya da başka bir koleksiyon `invalidArgument` ile
başarısız olur. `limit` verilmezse sayfada `FireConfig.pageSize` kadar doküman olur. `getPage` ve
`watchPages`, `limit` ya da `limitToLast`'tan sonra kullanılamaz. Yalnızca ilk sayfa cache'ten gelebilir:
çevrimdışıyken sonraki bir sayfa `unavailable` ya da `timeout` ile başarısız olur.

## Dinleme

```dart
final subscription = big.watchList().listen((result) {
  switch (result) {
    case FireSuccess(:final data):
      show(data);
    case FireFailure(:final error):
      print(error.code.name);
  }
});
```

İlk event cihazın bildiklerinden gelir, sonrakiler bir şey değiştiğinde. Cihaz hiçbir şey bilmiyorsa ilk
event sunucudan gelir, iki saniye cevap gelmezse de `unavailable` olur. Bu cihazdaki bir değişiklik
çevrimdışıyken bile hemen görünür. Ekran kapandığında aboneliği iptal edin.

Bir hata, stream'in hatası değil bir event'tir. Sunucudan gelen `permissionDenied` gibi bir hatadan sonra
başka event gelmez: yeniden denemek için yeniden dinleyin. `unavailable`'dan sonra ise sunucu cevap verir
vermez liste yine gelir.

## Widget

`FireBuilder` bütün bunları bir widget için yapar. Sorgu `build` içinde olabilir, çünkü eşit bir sorgu
yeniden okunmaz:

```dart
final list = FireBuilder(
  query: fire.clubs.orderBy((c) => c.name.ascending()).limit(20),
  builder: (context, result) => switch (result) {
    null => const Text('Loading'),
    FireSuccess(data: []) => const Text('No clubs yet.'),
    FireSuccess(:final data) => Column(
      children: [for (final club in data) Text(club.name)],
    ),
    FireFailure(:final error) => Text(error.code.name),
  },
);
```

Bir cevap gelene kadar sonuç `null`'dır. Bir hatadan sonra yeniden denemek için widget'a başka bir `key`
verin.

## Büyüyen liste

`watchPages`, değişiklikleri alan ve kullanıcı kaydırdıkça uzayan bir listedir:

```dart
final pages = byName.watchPages(pageSize: 20);
final subscription = pages.stream.listen((result) {
  if (result case FireSuccess(:final data)) {
    show(data.items);
    if (!data.hasMore) print('That is all.');
  }
});

final longer = await pages.loadMore();
if (longer case FireFailure(:final error)) print(error.code.name);
```

Bir `LivePages` döndürür. Onu saklayın, örneğin bir widget'ın state'inde, çünkü kaç sayfanın yüklendiğini o
bilir. Her event'te o ana kadarki bütün `items`, `hasMore` ve `isFromCache` ile bir `LoadedPages` vardır.

`loadMore` da uzayan listeyi döndürür. Başarısız olursa liste olduğu gibi kalır ve sonraki çağrı yeniden
dener. Çevrimdışıyken, sayfanın tamamı cache'te değilse `timeout` ile; yükleme sürerken son dinleyici
ayrılırsa `cancelled` ile başarısız olur. Kimse dinlemezken onu çağırmak kodda bir yanlıştır ve `StateError`
fırlatır.

Her `loadMore` önceki sayfaları yeniden okur,
[Maliyet](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.tr.md)
rehberi bunu açıklıyor.

## Sayma ve toplama

Sunucu bunu dokümanları göndermeden yapar:

```dart
final count = await big.count();
final members = await big.sum((c) => c.memberCount);
final rating = await big.average((c) => c.rating);
print('${count.dataOrNull} clubs, ${members.dataOrNull} members');
```

| Çağrı | Ne döndürür? | Sayısı olmayan bir doküman |
|---|---|---|
| `count()` | `int` | Sayılır |
| `sum(field)` | `double`, `int` tutan bir alan için de | 0 sayılır |
| `average(field)` | `double?`, hiçbir dokümanda sayı yoksa `null` | Dışarıda kalır |

Sunucuya ihtiyaçları var: çevrimdışıyken `unavailable` ya da `timeout` ile başarısız olurlar. Kuyruktaki bir
yazma henüz sayılmaz.

## Aynı addaki bütün koleksiyonlar

`fire.clubPosts` bir kulübün gönderilerini verir. `collectionGroup` bütün kulüplerin gönderilerini bulur:

```dart
final news = await fire
    .clubPosts(clubId: 'any')
    .collectionGroup()
    .where((p) => p.title.isEqualTo('News'))
    .getList();
```

Burada kulübün id'si değil, yalnızca `posts` adı önemlidir. Diğer sorguların istemediği iki şey gerekir: her
filtre ve her sıralama için bir index ve `match /{path=**}/posts/{postId}` için Security Rules. Bunlar
olmadan `failedPrecondition` ya da `permissionDenied` ile başarısız olur.

## Sunucu mu, cache mi?

```dart
final fresh = await fire.clubs.get(clubId, policy: ReadPolicy.serverOnly);
final quick = await big.getList(policy: ReadPolicy.cacheFirst);
```

`get` ve `getList` bir `ReadPolicy` alır. Dört değeri
[Çevrimdışı yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.tr.md#okumalar)
rehberinde.

## Başarısız olursa

| Kod | Neden? |
|---|---|
| `unavailable`, `timeout` | Sunucu cevap vermedi, cache de bilmiyor ya da sayma gibi cache'e sorulamayan bir çağrı |
| `permissionDenied` | Security Rules, o an ne bulursa bulsun, gizli bir dokümanı bulabilecek bir sorguya izin vermez |
| `failedPrecondition` | Bir index eksik. Onu oluşturan link `message` içinde |
| `invalidArgument` | Sorgu çalışamaz: `isIn` için değer yok, limit 0, cursor başka bir sıralamanın ya da koleksiyonun |
| `parse` | Bir doküman modele uymuyor. Hangisi olduğunu `path` söyler |

Bütün kodlar
[Hatalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md#kodların-anlamı)
rehberinde.

İmzalarda şu türleri görürsünüz: `FireQuery` herhangi bir sorgudur, her koleksiyon da bir sorgudur.
`SoftDeleteQuery` silinen dokümanları içermez, `DeletedQuery` yalnızca onları içerir. Bir koşul
`FireFilter`, bir sıralama `FireOrder`'dır. `FirestoreResult<T>`, `FireResult<T, FirestoreError>`'ın
kısasıdır. Bir sonucun neler yapabildiği, örneğin `fold` ve `map`,
[wonzy_firebase_core](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_core/README.tr.md)
sayfasında.
