# Test

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/testing.md) | **Türkçe**

`FakeFirestore`, bellekte çalışan bir Firestore'dur. Koleksiyonlarınızı kullanan kod onunla da uygulamadaki gibi
çalışır: Firebase projesi, emülatör ya da cihaz gerekmez.

```dart
import 'package:wonzy_firebase/testing.dart';
```

Örneklerdeki `clubs`,
[README'deki](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#hızlı-başlangıç)
`SoftDeleteCollectionRef<Club>`'dır. Üretilen koleksiyonlar da aynı şekilde çalışır.

- [Test yazma](#test-yazma)
- [Bir çağrının hata vermesini sağlamak](#bir-çağrının-hata-vermesini-sağlamak)
- [Çevrimdışı durum](#çevrimdışı-durum)
- [Widget testi](#widget-testi)
- [Giriş, dosyalar ve diğerleri](#giriş-dosyalar-ve-diğerleri)
- [Size söyleyemeyecekleri](#size-söyleyemeyecekleri)

## Test yazma

Onu `WonzyFire`'a `FirebaseFirestore.instance` yerine verin:

```dart
test('a new club is at the top of the list', () async {
  final fire = WonzyFire(FakeFirestore());
  final clubs = clubsOf(fire);
  await clubs.set('a', const Club(name: 'Chess', members: 3));
  await clubs.set('b', const Club(name: 'Go', members: 20));

  final result = await clubs
      .orderBy((f) => f['members'].descending())
      .getList();

  expect(result.dataOrNull?.map((club) => club.name), ['Go', 'Chess']);
});
```

Her test için yenisini kullanın, böylece testler birbirinin dokümanlarını görmez.

Sunucu zamanı cihazın zamanıdır. Test buna bağlıysa bir saat verin:

```dart
final db = FakeFirestore(clock: () => DateTime.utc(2027));
```

## Bir çağrının hata vermesini sağlamak

Sunucuya ulaşan her çağrıdan önce `onRequest`'e sorulur. Yalnızca var olmayan bir dokümanı değiştirmek için
sorulmaz: o `notFound` ile hata verir. Çağrının hangi kodla hata vereceğini ya da `null` döndürür:

```dart
db.onRequest = (request) => request.kind == FakeRequestKind.update
    ? FirestoreErrorCode.permissionDenied
    : null;

final result = await clubs.update('a', (f) => [f['name'].set('Go')]);

expect(result.errorOrNull?.code, FirestoreErrorCode.permissionDenied);
```

`FakeRequest`, çağrının ne yapmak istediğini söyler:

| Özellik | Ne söyler? |
|---|---|
| `kind` | Aşağıdaki `FakeRequestKind`'lardan biri |
| `path` | Doküman, örneğin `clubs/a`. Bir sorguda koleksiyonu ya da collection group'un adı |
| `data` | Oluşturma ve güncellemede dokümanın yazmadan sonraki tam hali, diğerlerinde `null` |

| `FakeRequestKind` | Hangi çağrılar? |
|---|---|
| `get` | Tek bir doküman, stream olarak da |
| `list` | Bir sorgu: listeler, sayfalar, stream'ler, toplamlar |
| `create` | Var olmayan bir dokümana yazma |
| `update` | Var olan bir dokümanı değiştirme. `set`, `softDelete` ve `restore` da |
| `delete` | `hardDelete` |

Bir batch ya da transaction dokümanlarının her biri için sorar ve biri reddedilirse bütünüyle başarısız olur.
`timeout`, `parse` ve `abortedByCaller` hiçbir zaman sunucudan gelmez. Onları döndürmek testteki bir yanlıştır:
çağrı `invalidArgument` ile hata verir ve sebebini `message` söyler.

Bir yazmanın hata verdiğini görmek için `permissionDenied` gibi kesin bir kod seçin. `unavailable` gibi geçici
olabilecek bir kodda SDK yazmayı saklar ve tekrar dener. Fake de öyle yapar: sonuç kuyruktaki bir yazmadır. Bir
sonraki yazmayla ya da `enableNetwork()` ile gönderilir. `unavailable` alan bir okuma, çevrimdışıyken olduğu gibi
cache'i kullanır.

Bir future döndürürseniz çağrı bekler. Böylece ekrana yüklenirken bakabilirsiniz. Hiç tamamlanmayan bir future ise
cevap vermeyen bir sunucudur.

## Çevrimdışı durum

```dart
await db.disableNetwork();
final receipt = (await clubs.set('a', club)).dataOrNull!;
expect(receipt.status, WriteStatus.queued);

await db.enableNetwork();
expect((await receipt.settled).isSuccess, isTrue);
```

Çevrimdışıyken okumalar yalnızca cihazın daha önce okuduğu ya da yazdığı verileri döndürür. Diğer her şey için ve
sonucu boş olan bir listede `unavailable` döner. Sayılar, toplamlar, ilkinden sonraki sayfalar,
`ReadPolicy.serverOnly` ve transaction'lar her zaman sunucu ister. Bir transaction asla kuyruğa alınmaz: hata verir.

Cevap almayan her yazma `FireConfig.writeTimeout` kadar, yani 5 saniye bekler. Testte bunu kısaltın, örneğin
`FireConfig(writeTimeout: Duration(milliseconds: 1))`.

`enableNetwork` yazmaları beklemez. `waitForPendingWrites` bekler, ondan sonra sunucu hepsine cevap vermiştir:

```dart
await db.enableNetwork();
await db.waitForPendingWrites();
```

## Widget testi

```dart
testWidgets('the screen hears about a new club', (tester) async {
  final clubs = clubsOf(WonzyFire(FakeFirestore()));
  await tester.pumpWidget(ClubNames(clubs));
  await tester.pumpAndSettle();
  expect(find.text('Chess'), findsNothing);

  await clubs.set('a', const Club(name: 'Chess', members: 3));
  await tester.pumpAndSettle();
  expect(find.text('Chess'), findsOneWidget);
});
```

## Giriş, dosyalar ve diğerleri

Diğer ürünler için bir fake yoktur. Onlarla ekranlarınızın arasına kendi yazdığınız küçük bir sınıfı koyun ve testte
onu değiştirin. Sonuçlarını oluşturmak kolaydır, çünkü her hata oluşturulabilir:

```dart
class NoConnection implements Account {
  @override
  Future<AuthResult<FireUser>> signIn(String email, String password) async =>
      const FireFailure(AuthError(AuthErrorCode.unavailable));
}
```

Başarılı bir sonuç `FireSuccess(FireUser(uid: 'u1'))` olarak yazılır. `StorageError`, `FunctionsError` ve
`RemoteConfigError` da aynı şekilde çalışır.

## Size söyleyemeyecekleri

- SDK'nın bu paketin kullanmadığı bir çağrısı, örneğin `withConverter` hakkında herhangi bir şey. Böyle bir çağrı
  `UnimplementedError` fırlatır.
- Security Rules'unuzun doğru olup olmadığı. Onları [emülatörle](https://firebase.google.com/docs/rules/unit-tests)
  test edin.
- Bir index'in eksik olup olmadığı. Bunu yalnızca gerçek bir proje, index'i oluşturan bir linkle söyler.
- Bir dokümanın çok büyük (1 MB) olup olmadığı ya da bir alanın `__name__` gibi Firestore'un ayırdığı bir adı
  taşıyıp taşımadığı.
- Bir `DocumentReference`'ın `arrayUnion`'da, `arrayRemove`'da ya da `&` veya `|` ile birleştirilmiş bir filtrede
  çalışıp çalışmadığı. SDK orada yalnızca kendi reference'larını kabul eder, bu yüzden fake `unknown` ile hata verir.
  Diğer her yerde reference çalışır.
- Firestore'un birlikte izin vermediği filtrelerle yapılan bir sorgunun hangi kodla hata vereceği. Burada her zaman
  `invalidArgument`'tır. SDK ve sunucu `failedPrecondition` ve `unknown` da kullanır.
- Bir platformun SDK'sının diğerlerinden farklı yaptığı şeyler.

Bir test dosyası ya `FakeFirestore`'u ya da `fake_cloud_firestore` paketini kullanabilir, ikisini birden değil: o
paket SDK'nın bütün `FieldValue`'larını değiştirir. Dosyaları teker teker taşıyın.

Fake'in gerçeğe uyması için bu paketin 30'dan fazla testi iki kez çalışır: bir kez onunla, bir kez de macOS'taki SDK
ve emülatörle. Bunlar değerleri, filtreleri, sayfaları, stream'leri, transaction'ları, reddedilen çağrıları ve
çevrimdışı geçen süreyi kapsar. Yalnızca fake ile test edilen şeyler ise SDK'nın dokümantasyonundan ve kaynak kodundan
geliyor.
