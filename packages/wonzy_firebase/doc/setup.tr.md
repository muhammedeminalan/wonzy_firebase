# Kurulum ve ayarlar

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.md) | **Türkçe**

Firestore'un bütün ayarları: adı ne, siz dokunmazsanız ne olur ve ne zaman değiştirilir. Hepsinin bir
varsayılanı var, yani başlamak için aşağıdaki ilk satır yeterli.

- [Bir kez oluşturun](#bir-kez-oluşturun)
- [Ne import edilir?](#ne-import-edilir)
- [Bütün ayarlar](#bütün-ayarlar)
- [Sizin yerinize yazılan alanlar](#sizin-yerinize-yazılan-alanlar)
- [Yeniden deneme](#yeniden-deneme)
- [Her çağrıyı görün](#her-çağrıyı-görün)
- [Dokümanları bellekte tutma](#dokümanları-bellekte-tutma)
- [Alttaki SDK](#alttaki-sdk)

## Bir kez oluşturun

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
```

Bunu `Firebase.initializeApp`'ten sonra oluşturun ve bütün uygulamada paylaşın. Birden fazlası birbirinden
habersizdir: her birinin kendi ayarları ve kendi belleği olur. Birinin batch'i, ötekinin koleksiyonu için
`StateError` fırlatır.

İkinci bir veritabanı ya da ikinci bir Firebase projesi için istediğiniz de budur:

```dart
final archive = WonzyFire(
  FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: 'archive'),
);
```

## Ne import edilir?

| `package:wonzy_firebase/` altındaki import | İçinde ne var? |
|---|---|
| `wonzy_firebase.dart` | Firestore ve annotation'lar. Çoğu uygulama bununla başlar |
| `firestore.dart` | Annotation'lar olmadan Firestore |
| `auth.dart`, `storage.dart`, `functions.dart`, `remote_config.dart` | Her biri tek bir ürün |
| `core.dart` | Hepsinin ortak kullandığı ve her birinin de export ettiği türler: `FireResult`, `FireError`, `PageResult`, `RetryPolicy` |
| `testing.dart` | `FakeFirestore`, yalnızca testler için |

## Bütün ayarlar

```dart
final fire = WonzyFire(
  firestore,
  config: FireConfig(
    metaFields: const MetaFields(createdAt: 'created_at'),
    readTimeout: const Duration(seconds: 8),
    writeTimeout: const Duration(seconds: 3),
    retry: const RetryPolicy(maxAttempts: 2),
    pageSize: 50,
    pageProbe: PageProbe.optimistic,
    onUnexpectedError: (error) => report(error, error.stackTrace),
    observer: logSlowCalls,
  ),
);
```

| `FireConfig` ayarı | Varsayılan | Ne yapar? |
|---|---|---|
| `metaFields` | `MetaFields()` | Sizin yerinize yazılan alanların adları |
| `readTimeout` | 10 saniye | Bir okumanın tek denemesi ya da bütün bir transaction sunucuyu ne kadar bekler? `get`, `getList` ve ilk sayfa sonra cache'e bakar, orada da yoksa `timeout` ile başarısız olur |
| `writeTimeout` | 5 saniye | Bir yazma, sunucunun onayını ne kadar bekler? Bu süre dolarsa sonuç yine başarılıdır, durumu `WriteStatus.queued` olur |
| `retry` | `RetryPolicy()` | Bir okuma kaç kez yeniden denenir? |
| `pageSize` | 20 | `getPage` ve `watchPages` söylemediğinde sayfanın boyutu |
| `pageProbe` | `PageProbe.lookahead` | Sayfa, arkasında bir sayfa daha olduğunu nasıl anlar? `lookahead` bir doküman fazla okur, `optimistic` sayfa doluysa var sayar |
| `onUnexpectedError` | Yok | Bug'a benzeyen her hatayı alır. Bkz. [Hatalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md#beklenmeyenleri-raporlama) |
| `observer` | Yok | Her çağrıyı alır, [aşağıya](#her-çağrıyı-görün) bakın |

Birini okumanız gerekirse hepsi `fire.config` içinde. `pageSize: 0` gibi çalışması mümkün olmayan bir ayar,
ilk çağrıda değil hemen burada `ArgumentError` fırlatır.

## Sizin yerinize yazılan alanlar

Her doküman oluşturulma ve son değişiklik zamanını alır, ikisi de sunucudan gelir. Soft delete kullanan bir
koleksiyon üç alan daha alır. Başka adlar kullanmak için `MetaFields`'e veritabanınızdaki adları verin:

```dart
const names = MetaFields(
  createdAt: 'created_at',
  updatedAt: 'updated_at',
  isDeleted: 'is_deleted',
  deletedAt: 'deleted_at',
  deletedBy: 'deleted_by',
);
```

Adlar bu `WonzyFire`'ın bütün koleksiyonları için geçerlidir. Aynı olan iki ad, boş bir ad ve içinde nokta
olan bir ad `ArgumentError` fırlatır. Üretilen bir model bu adları bilmez. Modelinizde zamanlardan biri için
bir alan varsa ona aynı adı verin: `@FireField(name: 'created_at') final DateTime? createdAt;`. Yoksa alan
`null` kalır.

Bir koleksiyonun iki zamandan hangisini alacağını `FireTimes` söyler. Annotation'a ya da elle yazdığınız
koleksiyona verilir:

```dart
final visits = CollectionRef<Visit>(
  fire,
  path: 'visits',
  fromDoc: Visit.fromDoc,
  toMap: (visit) => visit.toMap(),
  times: FireTimes.created,
);
```

| Değer | `createdAt` | `updatedAt` | Neye uygun? |
|---|---|---|---|
| `FireTimes.both`, varsayılan | Evet | Evet | Çoğu koleksiyon |
| `FireTimes.created` | Evet | Hayır | Hiç değişmeyen dokümanlar, örneğin bir log |
| `FireTimes.updated` | Hayır | Evet | Bir sayaç |
| `FireTimes.none` | Hayır | Hayır | Başka kodların da okuduğu ve fazladan alan içeremeyen dokümanlar |

`hasCreated` ve `hasUpdated` aynı bilgiyi kodda verir. Sizin yerinize yazılmayan bir zaman sıradan bir
alandır: modelinizde olabilir ve onu siz yazabilirsiniz.

## Yeniden deneme

`unavailable` ya da `aborted` ile başarısız olan bir okuma yeniden denenir, toplamda üç kez: 250 ve 500
milisaniye sonra.

```dart
const patient = RetryPolicy(
  maxAttempts: 5,
  delays: [Duration(milliseconds: 200), Duration(seconds: 1)],
);
const once = RetryPolicy.none;
```

`maxAttempts` ilk denemeyi de sayar. `delays` aradaki beklemelerdir, sayıları yetmezse sonuncusu
tekrarlanır. Hiçbir yazma yeniden denenmez: iki kez uygulanabilirdi.

## Her çağrıyı görün

`observer` bir `FireObserver`'dır: SDK'ya yapılan her çağrıdan sonra bir `FireCall` ile çağrılan bir
fonksiyon:

```dart
void logSlowCalls(FireCall call) {
  if (call.duration < const Duration(seconds: 1)) return;
  final place = call.path ?? 'several collections';
  print('${call.operation.name} $place: ${call.duration.inMilliseconds} ms');
}
```

| `FireCall` özelliği | Ne söyler? |
|---|---|
| `operation` | Ne yapıldı, bir `FireOperation` olarak |
| `path` | Nerede, id'ler olmadan: `clubs/{id}/posts`. Batch ve transaction için `null` |
| `duration` | Bütün denemelerle birlikte ne kadar sürdü. Bir stream'in sonraki event'lerinde sıfır |
| `documentCount` | Kaç doküman geldi ya da yazıldı. Bir stream'in sonraki event'lerinde kaç dokümanın değiştiği. Toplamlarda ve bir hatadan sonra 0 |
| `reads` | Firestore'un büyük olasılıkla kaç okuma faturalayacağı |
| `isLocal` | Sunucu işin içinde değildi: cevap cache'ten geldi ya da yazma kuyrukta |
| `errorCode` | Neden başarısız oldu, ya da `null` |

`FireOperation`'ın her çağrı türü için bir değeri var: `get`, `getList`, `getPage`, `count`, `sum`,
`average`, `watch`, `watchList`, `set`, `update`, `softDelete`, `restore`, `hardDelete`, `batch`,
`transaction` ve bütün bir sorguya yazmadan önceki arama için `findAll`. Sonraki sürümler yenilerini
ekleyebilir, bu yüzden `switch`'i `_` ile bitirin. `add`, `set` olarak; `watchPages`, `watchList` olarak;
bütün bir sorguya yazma ise bir `findAll` ve her grup için bir `batch` olarak sayılır.

Bir `FireCall`'da ne id ne de bir alanın değeri vardır. Yani onu analytics'e ya da performans izlemenize
gönderebilirsiniz. Observer'ın fırlattığı her şey yok sayılır. Bu sayılarla ne yapılacağı
[Maliyet](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.tr.md)
rehberinde.

## Dokümanları bellekte tutma

`FireCache`, aynı dokümanın ikinci `get`'ini ücretsiz yapar. Üretilen bir koleksiyon onu constructor'ında,
elle yazılan bir koleksiyon `cache` parametresiyle alır:

```dart
final profiles = ClubCollection(
  fire,
  cache: const FireCache(ttl: Duration(minutes: 10), maxEntries: 200),
);
final first = await profiles.get(clubId); // One read.
final again = await profiles.get(clubId); // No read.
```

| `FireCache` ayarı | Varsayılan | Ne yapar? |
|---|---|---|
| `ttl` | 5 dakika | Bir doküman okunduktan sonra ne kadar kullanılır? |
| `maxEntries` | 100 | Bir koleksiyon kaç doküman tutar? En uzun süredir kullanılmayan ilk önce gider |

Bellek `WonzyFire`'a aittir: yolu aynı ve ayarları eşit olan iki koleksiyon onu paylaşır. `fire.clubs`'ın
belleği yoktur, bu yüzden `cache` verdiğiniz koleksiyondan okuyun. Aynı `WonzyFire` üzerinden yapılan bir
yazma dokümanı bellekten çıkarır, doğrudan SDK ile yapılan çıkarmaz. Başkalarının değişiklikleri `ttl`
dolunca görünür. Bunun önemli olduğu yerde `watch` kullanın ya da hemen sormak için `ReadPolicy.serverOnly`
verin.

Kullanıcı çıkış yaptığında belleği boşaltın. Yoksa sonraki kullanıcı okuma izni olmayan dokümanları görür.
Bu çağrı, SDK'nın cihazda tuttuğu cache'e dokunmaz:

```dart
fire.clearCache();
```

## Alttaki SDK

Bu paketin kapsamadığı her şeyi SDK yapmaya devam eder. Hiçbir şey gizli değil:

| Özellik | Nedir? | Bunu bilin |
|---|---|---|
| `fire.nativeFirestore` | `FirebaseFirestore` | Çağrıları `FirebaseException` fırlatır |
| `clubs.nativeReference` | `CollectionReference` | Sorguları soft delete ile silinenleri de bulur, onunla yapılan yazmalar zaman alanlarını doldurmaz |
| `query.nativeQuery` | Soft delete koşulu dahil bütün koşullarıyla `Query` | `observer` onun okumalarını görmez. Sorgu çalışamayacaksa onu istemek `FirestoreError` fırlatır |
| `batch.nativeBatch`, `transaction.nativeTransaction` | `WriteBatch`, `Transaction` | Bkz. [Yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.tr.md#birden-fazla-yazma-birlikte) |

Örneğin geliştirirken emulator kullanmak için:

```dart
fire.nativeFirestore.useFirestoreEmulator('localhost', 8080);
```

Ya da verileri tarayıcıda da cihazda saklamak için. Bu olmadan tarayıcıda kapalıdır:

```dart
fire.nativeFirestore.settings = const Settings(persistenceEnabled: true);
```

İkisi de ilk çağrıdan önce gelir.

`WonzyFire` ayrıca bir `clock` alır: bellekteki bir dokümanın ne kadar eski olduğunu söyleyen bir
`FireClock`. Uygulamanın buna ihtiyacı yoktur. Bir test kendi saatini verebilir, örneğin `clock: () =>
DateTime.utc(2027)`. Verilmezse `systemClock` kullanılır.
