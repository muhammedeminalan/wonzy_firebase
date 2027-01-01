# wonzy_firebase

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.md) | **Türkçe**

Flutter için Cloud Firestore: tipli sonuçlar, soft delete, sayfalama ve çevrimdışı olmayı hesaba katan
yazma işlemleri. Yakalamanız gereken exception yok. Koleksiyonlar sınıflarınızdan üretilir ya da elle
yazılır.

```dart
final result = await clubs.softDelete(clubId, actorId: userId);
```

- **Tipli sonuçlar.** Her çağrı ya başarı ya da hata döndürür. Hatanın `switch` ile ayırabileceğiniz
  bir kodu vardır.
- **Tipli alanlar.** `c.memberCount.isGreaterThan('10')` derlenmez.
- **Çevrimdışıyken doğruyu söyler.** Kuyruktaki bir yazmaya "kaydedildi" demez. Cache'te olmayan bir
  dokümana "yok" demez.
- **Soft delete.** Kimin, ne zaman sildiği yazılır, sorgular dokümanı gizler, `restore` geri getirir.
- **Sayfalar.** Sıralama değeri eşit olan dokümanlar kaybolmaz ve tekrarlanmaz. Canlı liste olarak da
  çalışır.
- **Görünen maliyet.** Bir observer, her çağrının kaç doküman okuduğunu söyler.
- **İhtiyacınız olan diğer her şey:** batch, transaction, stream, aggregate, OR filtreleri, bir
  sorgunun tamamına yazma, bellek cache'i ve bir widget.

Bu erken bir sürüm: API 1.0'dan önce değişebilir. Sırada ne olduğunu
[yol haritası](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/docs/roadmap.md) (İngilizce)
anlatıyor.

**Bu sayfada:**
[Hızlı başlangıç](#hızlı-başlangıç) ·
[Generator kullanmadan](#generator-kullanmadan) ·
[Sorgular ve sayfalar](#sorgular-ve-sayfalar) ·
[Yazma işlemleri](#yazma-işlemleri) ·
[Batch ve transaction](#batch-ve-transaction) ·
[Hatalar](#hatalar) ·
[Kullanıcı girişi](#kullanıcı-girişi) ·
[Dosyalar](#dosyalar) ·
[Functions](#functions) ·
[Remote Config](#remote-config) ·
[Rehberler](#rehberler) ·
[Sınırlar](#sınırlar) ·
[Diğer paketlerle karşılaştırma](#diğer-paketlerle-karşılaştırma) ·
[Uyumluluk](#uyumluluk) ·
[Sürümler](#sürümler)

## Hızlı başlangıç

Paketi ekleyin. Uygulamanızın ayrıca `firebase_core` paketine ve bir Firebase projesine ihtiyacı var.
Kurulumu [Firebase dokümantasyonu](https://firebase.google.com/docs/flutter/setup) anlatıyor.

```sh
flutter pub add wonzy_firebase cloud_firestore firebase_core \
  dev:wonzy_firebase_generator dev:build_runner
```

Bir sınıfa annotation ekleyin. Sınıf aynı zamanda `json_serializable` ya da `freezed` de kullanabilir:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'club.g.dart';

@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
```

Koleksiyonu üretin ve kullanın:

```sh
dart run build_runner build
```

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
```

```dart
final page = await fire.clubs
    .where((c) => c.name.isEqualTo('Chess'))
    .orderBy((c) => c.memberCount.descending())
    .getPage(limit: 20);

final updated = await fire.clubs.update(
  id,
  (c) => [c.memberCount.increment(1)],
);
if (updated.isSuccess) print('One more member.');

final deleted = await fire.clubs.softDelete(id, actorId: uid);
if (deleted.isSuccess) print('Deleted. restore() brings it back.');
```

Bir alanın hangi tiplerde olabileceğini ve alt koleksiyonların nasıl çalıştığını
[generator](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md)
sayfası anlatıyor.

## Generator kullanmadan

Koleksiyonu elle tanımlayın. Her model olur. Bu durumda alanların tipi yoktur: generator ile
`c.memberCount` olan şey, onsuz `f['memberCount']` olur. Bu sayfanın devamı böyle yazıldı ve içindeki
her şey iki yolla da çalışır.

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';
```

```dart
class Club {
  const Club({required this.name, this.id = '', this.members = 0});

  Club.fromDoc(FireDoc doc)
    : id = doc.id,
      name = doc.data['name']! as String,
      members = doc.data['members']! as int;

  final String id;
  final String name;
  final int members;

  Map<String, Object?> toMap() => {'name': name, 'members': members};
}

SoftDeleteCollectionRef<Club> clubsOf(WonzyFire fire) => SoftDeleteCollectionRef(
  fire,
  path: 'clubs',
  fromDoc: Club.fromDoc,
  toMap: (club) => club.toMap(),
);
```

```dart
final fire = WonzyFire(FirebaseFirestore.instance);
final clubs = clubsOf(fire);
```

```dart
final added = await clubs.add(const Club(name: 'Chess'));
if (added.isSuccess) print('Added.');

switch (await clubs.get(clubId)) {
  case FireSuccess(data: final club?):
    print(club.name);
  case FireSuccess():
    print('There is no such club.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

`CollectionRef` aynı şeyin soft delete'siz halidir. `createdAt` ve `updatedAt` sizin yerinize yazılır:
`MetaFields` adlarını değiştirir, `times: FireTimes.none` ise bir koleksiyonda bunları hiç yazmaz. Bir
dokümanın altındaki koleksiyonda, üst dokümanların id'leri yolun içinde adıyla belirtilir: `path:
'clubs/{clubId}/posts', ids: {'clubId': clubId}`.

## Sorgular ve sayfalar

```dart
final query = clubs
    .where((f) => f['members'].isGreaterThan(10))
    .orderBy((f) => f['members'].descending());

final list = await query.getList();

final first = await query.getPage(limit: 20);
final next = first.dataOrNull?.next;
if (next != null) {
  final second = await query.getPage(limit: 20, after: next);
}
```

```dart
final subscription = query.watchList().listen((event) {
  switch (event) {
    case FireSuccess(:final data):
      showClubs(data);
    case FireFailure(:final error):
      showError(error);
  }
});
```

Değişiklikleri dinleyen ve sayfa sayfa büyüyen bir liste:

```dart
final pages = clubs.orderBy((f) => f['name'].ascending()).watchPages();
final subscription = pages.stream.listen((event) {
  if (event case FireSuccess(:final data)) showClubs(data.items);
});
await pages.loadMore(); // When the user has scrolled to the end.
```

Sorgusu doğrudan `build` içinde olan bir widget. Eşit bir sorguyla yeniden build edilince hiçbir şeyi
tekrar okumaz:

```dart
final widget = FireBuilder(
  query: clubs.orderBy((f) => f['name'].ascending()),
  builder: (context, clubs) => switch (clubs) {
    null => const Text('Loading'),
    FireSuccess(:final data) => Text('${data.length} clubs'),
    FireFailure(:final error) => Text(error.code.name),
  },
);
```

Koşullar birleştirilebilir, eşleşen dokümanlar sayılabilir ve toplu olarak güncellenebilir:

```dart
final popular = clubs.where(
  (f) => f['members'].isGreaterThan(20) | f['name'].isEqualTo('Chess'),
);

final count = await popular.count();
final members = await popular.sum((f) => f['members'].asNumber);
final result = await popular.updateAll((f) => [f['popular'].set(true)]);
```

Karşılaştırma yapan bir koşul aynı zamanda o alana göre sıralar: `members` alanı olmayan bir kulüp,
adı Chess olsa bile bu sonuçta yer almaz.

`collectionGroup()` aynı adı taşıyan bütün koleksiyonların dokümanlarını bulur, örneğin bütün
kulüplerin gönderilerini.

## Yazma işlemleri

```dart
final result = await clubs.update(
  clubId,
  (f) => [f['name'].set('Chess club'), f['members'].increment(1)],
);

switch (result) {
  case FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)):
    print('Saved.');
  case FireSuccess(data: final receipt):
    print('Saved on this device. It is sent when the device is online.');
    final answer = await receipt.settled;
    if (!answer.isSuccess) print('The server did not accept it.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

```dart
await clubs.softDelete(clubId, actorId: userId);
await clubs.restore(clubId);
final trash = await clubs.onlyDeleted().getList();
await clubs.hardDelete(clubId); // For good.
```

## Batch ve transaction

```dart
await fire.runBatch((batch) {
  clubs.inBatch(batch)
    ..softDelete(oldId, actorId: userId)
    ..update(newId, (f) => [f['members'].set(1)]);
});

final result = await fire.runTransaction((transaction) async {
  final part = clubs.inTransaction(transaction);
  final club = await part.get(clubId);
  if (club == null) throw const TransactionAbort('There is no such club.');
  if (club.members >= 30) throw const TransactionAbort('The club is full.');
  part.update(clubId, (f) => [f['members'].set(club.members + 1)]);
  return club.members + 1;
});

final reason = result.errorOrNull?.reason; // What was given to TransactionAbort.
```

## Hatalar

Hiçbir çağrı exception fırlatmaz, bu yüzden her sonuca bakın: kullanılmayan bir sonuç için analyzer
uyarı verir. Buradaki kısa örneklerde bu kısım atlandı.

`FirestoreError.code` bir enum'dur: `permissionDenied`, `notFound`, `unavailable`, `timeout`, `parse`
ve diğerleri. Orijinal hata `cause`, stack trace'i `stackTrace` içindedir. Beklenmeyenleri raporlamak
için:

```dart
final fire = WonzyFire(
  FirebaseFirestore.instance,
  config: FireConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

| Durum | Ne alırsınız |
|---|---|
| Doküman yok | `null` ile başarı |
| Cihaz çevrimdışı ve doküman cache'te yok | `unavailable` |
| Sunucu zamanında cevap vermiyor ve doküman cache'te var | Cache'teki doküman |
| Bir yazma zamanında onaylanmadı | `WriteStatus.queued` ile başarı |
| Sunucu kuyruktaki bir yazmayı sonradan reddetti | `WriteReceipt.settled` içinde bir hata |
| Listedeki bir doküman modele uymuyor | Dokümanın yoluyla birlikte `parse` |

Sunucuya ulaşılamadığında okumalar tekrar denenir. Yazmalar asla tekrar denenmez, çünkü iki kez
uygulanabilirler.

## Kullanıcı girişi

```dart
import 'package:wonzy_firebase/auth.dart';
```

```dart
final auth = WonzyAuth(FirebaseAuth.instance);
final result = await auth.signInWithEmail(email: email, password: password);
```

E-posta ve şifre, Google, Apple, telefon, misafir kullanıcı, ikinci faktör, hesap bağlama, yeniden kimlik
doğrulama ve hesap silme. Hatalar tiplidir ve bir adresin hesabı olup olmadığını söylemez. Hangisinin hangi
platformda çalıştığı [Kullanıcı
girişi](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/auth.tr.md)
rehberinde.

`firebase_auth` bu paketle birlikte gelir, yalnızca Firestore kullanan uygulamaya da.

## Dosyalar

```dart
import 'package:wonzy_firebase/storage.dart';
```

```dart
final storage = WonzyStorage(FirebaseStorage.instance);
final upload = storage.uploadBytes(path, bytes, contentType: 'image/jpeg');
final result = await upload.result;
```

Yüklemeler ilerlemesini gösterir; duraklatılabilir, devam ettirilebilir ve iptal edilebilir. Ayrıca:
indirme, URL, metadata, sayfa sayfa listeleme ve silme. Boyut ve tip sınırları ile bir URL'yi kimin
okuyabileceği [Dosyalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/files.tr.md) rehberinde.

`firebase_storage` da bu paketle birlikte gelir.

## Functions

```dart
import 'package:wonzy_firebase/functions.dart';
```

```dart
final joinClub = functions.callable<String, int>(
  'joinClub',
  encode: (clubId) => {'clubId': clubId},
  decode: (answer) {
    final json = answer! as Map<String, Object?>;
    return (json['place']! as num).toInt();
  },
);

final result = await joinClub('chess');
```

Bir callable function'ı tipleriyle bir kez tanımlayın, sonra normal bir metot gibi çağırın. Hataları, zaman
sınırlarını ve plugin'in bir Android uygulamasına ne eklediğini
[Functions](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/functions.tr.md)
rehberi anlatıyor.

`cloud_functions` da bu paketle birlikte gelir.

## Remote Config

```dart
import 'package:wonzy_firebase/remote_config.dart';
```

```dart
final config = WonzyRemoteConfig(FirebaseRemoteConfig.instance);
```

```dart
const maxMembers = RemoteInt('max_members', defaultValue: 30);

final limit = config.value(maxMembers);
```

Bir parametrenin tipi ve varsayılan değeri tek bir yerdedir. Konsola yanlış bir değer girilirse
varsayılan değer gelir. Enum, JSON ve canlı güncellemeler
[Remote Config](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/remote-config.tr.md) rehberinde.

`firebase_remote_config` da bu paketle birlikte gelir.

## Rehberler

Her çağrı, ayar ve annotation; bir örnekle ve başarısız olduğunda ne döndürdüğüyle:

- [Kurulum ve ayarlar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.tr.md):
  bütün ayarlar, alan adları, yeniden denemeler, bellek, alttaki SDK.
- [Modeller ve koleksiyonlar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.tr.md):
  bütün annotation'lar, elle yazılan koleksiyon, tipli alanlar.
- [Sorgular](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.tr.md):
  tek doküman, filtreler, sıralama, sayfalar, stream'ler, widget, toplamlar.
- [Yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.tr.md):
  bir alanın bütün değişiklikleri, receipt'ler, bütün sorgular, batch'ler, transaction'lar.
- [Soft delete](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/soft-delete.tr.md):
  ne yazılır, çöp kutusu, eski dokümanlar.
- [Çevrimdışı yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.tr.md):
  kullanıcıya ne zaman ne söylemeli.
- [Maliyet](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/cost.tr.md):
  her çağrının okuma sayısı ve daha az okumanın yolları.
- [Hatalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/errors.tr.md):
  bütün kodlar, eksik index'ler, modele uymayan dokümanlar.
- [Test](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/testing.tr.md):
  bellekte çalışan Firestore, hata veren çağrılar, çevrimdışı bir cihaz.
- [Kullanıcı
  girişi](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/auth.tr.md):
  bütün giriş yolları, platformları ve hesap silme.
- [Dosyalar](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/files.tr.md):
  yükleme, sınırlar, URL'ler, listeleme.
- [Functions](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/functions.tr.md):
  tipli çağrılar, kendi hatalarınız, zaman sınırları, App Check.
- [Remote Config](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/remote-config.tr.md):
  tipli parametreler, yeni değerlerin ne zaman geldiği, canlı güncellemeler.
- [App Check](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/app-check.tr.md):
  kurulum, debug token'ları ve reddedilen bir çağrının nasıl göründüğü.
- [Crashlytics](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/crashlytics.tr.md):
  beklenmeyen hataları kullanıcı verisi olmadan raporlama.
- [`cloud_firestore`'dan](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-cloud-firestore.tr.md)
  ve [`cloud_firestore_odm`'den](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-odm.tr.md)
  geçiş: elinizdeki uygulamayı taşıma.

## Sınırlar

- Soft delete uygulamanızın kendi kuralıdır. Firestore bunu bilmez: Security Rules'unuzun bunu zorunlu
  kılması, diğer istemcilerin de buna uyması gerekir.
- Soft delete kullanan bir koleksiyonu sıralayan sorgu index ister, çünkü hem filtresi hem sıralaması
  vardır. Hata mesajında index'i oluşturan bir link bulunur.
- Sorgular `isDeleted` alanı olmayan dokümanları bulmaz, örneğin bu paketi kullanmadan önce
  yazılanları. Bunları id ile okumak çalışır.
- SDK verileri cihazda saklamıyorsa (persistence kapalıysa) ve uygulama yazma gönderilmeden kapanırsa,
  kuyruktaki yazma kaybolur. Web'de varsayılan budur.
- Zaman aşımından sonra da bir transaction uygulanabilir.
- Henüz sarılmamış Firestore özelliklerine `nativeQuery`, `nativeReference` ve `nativeFirestore` ile
  ulaşabilirsiniz.

## Diğer paketlerle karşılaştırma

Ocak 2027'de kontrol edildi. Daha fazla paket ve onların daha iyi yaptığı şeyler
[tam tabloda](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/docs/feature-matrix.md) (İngilizce).

| | wonzy_firebase | `cloud_firestore` | `firestore_odm` |
|---|---|---|---|
| Hatalar | Tipli sonuçlar | Exception | Exception |
| Soft delete | Var | Yok | Yok |
| Kuyruktaki ve onaylanmış yazmayı ayırır | Evet | Hayır | Hayır |
| Kod üretimi olmadan çalışır | Evet | Evet | Hayır |
| Tipli alan adları | Generator ile var | Yok | Var |
| Aggregate, OR filtreleri | Var | Var | Var |
| Sayfa sayfa büyüyen canlı liste | Var | Yok | Yok |
| Bir çağrının kaç doküman okuduğunu söyler | Evet | Hayır | Hayır |

## Uyumluluk

| | Desteklenen |
|---|---|
| Flutter | 3.38.1 veya üstü |
| Dart | 3.10 veya üstü |
| `cloud_firestore` | 6.10.0 ve üstü, 8.0.0 hariç |
| `firebase_auth` | 6.6.1 ve üstü, 8.0.0 hariç |
| `firebase_storage` | 13.6.0 ve üstü, 15.0.0 hariç |
| `cloud_functions` | 6.5.0 ve üstü, 8.0.0 hariç |
| `firebase_remote_config` | 6.7.0 ve üstü, 8.0.0 hariç |
| `wonzy_firebase_generator` | `wonzy_firebase` ile aynı minor sürüm |

`cloud_firestore`'un yeni sürümleri bundan daha yeni bir Flutter ister. Pub, SDK'nıza uyan en yeni
sürümü seçer.

Testler macOS'ta Firestore emülatörüne karşı çalışıyor. Diğer platformlar aynı Dart kodunu kullanıyor
ama henüz otomatik test edilmiyor. Giriş ve dosya işlemleri yalnızca Firebase olmadan test edildi.

## Sürümler

Paket [semantic versioning](https://semver.org) kullanır. Yayındaki ilk uygulamalar bir şeyin değişmesi
gerektiğini göstermezse 1.0.0, 0.8'in aynısı olacak. 1.0.0'dan sonra bir minor sürüm şunları
ekleyebilir:

- yorumunda bunun olabileceği yazan enum'lara yeni değer, sealed class'lara yeni durum: bunların üzerindeki
  `switch`'i `_` ile bitirin,
- `WonzyFire`'a, bir koleksiyonun alanlarına ve interface'lere yeni üye. Modellerinizdeki bir
  adı artık paketin kendisi kullanıyorsa generator bunu söyler.

`@experimental` ile işaretli olanlar minor sürümde değişebilir.

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
