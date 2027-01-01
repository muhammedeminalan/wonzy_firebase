# Maliyet

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.md) | **Türkçe**

Firestore okunan, yazılan ya da silinen her doküman için ücret alır. Uygulamalar parayı en çok okumalarda,
çoğu zaman da farkında olmadan boşa harcar.

Örneklerdeki `clubs`,
[README'deki](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#hızlı-başlangıç)
`SoftDeleteCollectionRef<Club>`'dır. Fiyatlar için bkz.
[Firestore fiyatlandırması](https://firebase.google.com/docs/firestore/pricing).

## Önce okumalarınızı sayın

Bir observer, SDK'ya yapılan her çağrıda haberdar edilir:

```dart
var reads = 0;
final fire = WonzyFire(
  firestore,
  config: FireConfig(
    observer: (call) {
      reads += call.reads;
      // Such as: FireCall(getList, clubs, 84 ms, 20 documents, 20 reads)
      print(call);
    },
  ),
);
```

Bir ekranı açın, sayıya bakın, geri dönüp tekrar açın. İki kez okunan bir liste ya da her build'de yeniden
başlayan bir stream hemen ortaya çıkar. `FireCall`'da id ve değer yoktur, yani onu analytics'inize
gönderebilirsiniz.

`reads` bir tahmindir. Geçerli olan faturadır.

## Bütün çağrılar

| Çağrı | Okuma |
|---|---|
| `get` | 1, doküman yoksa da |
| `getList` | Her doküman için 1, en az 1 |
| `getPage` | `getList` gibi, artı başka sayfa olup olmadığını bilmek için 1 |
| `count`, `sum`, `average` | Eşleşen her 1000 doküman için 1 |
| `watch`, `watchList`, `FireBuilder` | Başlangıçta her doküman için 1, her değişiklik için 1 |
| `watchPages` | `watchList` gibi, `loadMore` önceki sayfaları da yeniden okur |
| `updateAll`, `softDeleteAll`, `restoreAll`, `hardDeleteAll` | Her doküman için 1, artı bir yazma ya da silme |
| `update`, `set`, `softDelete` ve diğer tekil yazmalar | 0 |
| `runTransaction` | Her `get` için 1, tekrarlandığında yeniden |

Yerel cache'ten gelen cevap ücretsizdir. Aynı anda yapılan özdeş okumalar tek okuma sayılır. Android ve
Apple platformlarında özdeş stream'ler de öyle. İki ya da daha fazla alanı karşılaştıran bir sorguda,
bakılan [index kayıtları](https://firebase.google.com/docs/firestore/pricing) için de ücret alınır.

## Daha az okuyun

**Liste değil, sayfa yükleyin.** Limitsiz bir `getList` her yeni dokümanla daha pahalı olur.

```dart
final page = await clubs.getPage(limit: 20);
```

`FireConfig` içindeki `PageProbe.optimistic`, her sayfadaki o fazladan bir okumayı ortadan kaldırır. O zaman
son sayfa boş gelebilir.

**Sunucuda sayın.** Bu, 1000 kulübe kadar tek bir okumadır, her biri için bir okuma değil:

```dart
final big = await clubs.where((f) => f['members'].isGreaterThan(100)).count();
```

**Birçok ekranın okuduğu dokümanları bellekte tutun**, örneğin bir kullanıcının profilini:

```dart
final cached = SoftDeleteCollectionRef<Club>(
  fire,
  path: 'clubs',
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
  cache: const FireCache(ttl: Duration(minutes: 10)),
);
```

On dakika içinde aynı kulübü ikinci kez `get` ile okumak ücretsizdir. Bu cihazın yaptığı bir yazma onu
bellekten siler. Başka bir cihazın değişikliği o süre dolana kadar görülmez.

**Cihazda olanı gösterin**, eğer liste pek değişmiyorsa:

```dart
final list = await clubs.getList(policy: ReadPolicy.cacheFirst);
```

**Bir kez dinleyin.** Durup yeniden başlayan bir stream'de bütün dokümanlar için yeniden ücret alınabilir.
`FireBuilder` ile, aynı sorguyla yeniden build edilince dinleme sürer. `StreamBuilder` ile stream'i `build`
içinde değil `initState` içinde oluşturun.

**Uzun bir canlı liste için sayfaları dikkatli kullanın.** `watchPages` ile 20'lik beş sayfa
20 + 40 + 60 + 80 + 100 = 300 okuma tutar, `getPage` ile 100. Çoğu zaman ilk sayfa için canlı veri, gerisi için
`getPage` yeterlidir.
