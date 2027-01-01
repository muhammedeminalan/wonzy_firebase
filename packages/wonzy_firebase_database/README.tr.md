# wonzy_firebase_database

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_database/README.md) | **Türkçe**

Flutter için Firebase Realtime Database: tipli sonuçlar, sayfalama ve çevrimdışı olmayı hesaba katan yazma
işlemleri. Yakalamanız gereken exception yok.

```dart
final result = await messages.push(const Message(author: 'Ada', text: 'Hi'));
```

- **Tipli sonuçlar.** Her çağrı ya başarı ya da hata döndürür. Hatanın `switch` ile ayırabileceğiniz bir
  kodu vardır. Modele uymayan bir child (alt düğüm), yolunu da söyleyen bir hatadır, çökme değil.
- **Çevrimdışıyken doğruyu söyler.** SDK'da bir yazmanın future'ı cihaz çevrimdışıyken tamamlanmaz. Burada
  birkaç saniye sonra döner ve yazmanın kuyrukta olduğunu söyler.
- **Gerçek sebebi söyleyen hatalar.** iOS ve macOS'ta SDK, ağ yokken yapılan bir okumaya "permission denied"
  der. Burada `unavailable` olur.
- **İki yönde sayfalama.** Değeri eşit olan child'lar kaybolmaz ve tekrarlanmaz.
- **Uygulamayı durduran hiçbir şey yok.** Adında `.` olan bir alan ya da yanlış bir sınır değeri, iOS
  uygulamasını SDK'nın içinde durdurur. Burada bu bir hatadır ve hiçbir şey gönderilmez.

Bu erken bir sürüm: API 1.0'dan önce değişebilir. Cloud Firestore için olan
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
paketinin yan paketidir ve ona ihtiyaç duymaz.

**Bu sayfada:**
[Firestore mu, Realtime Database mi?](#firestore-mu-realtime-database-mi) ·
[Hızlı başlangıç](#hızlı-başlangıç) ·
[Bütün çağrılar](#bütün-çağrılar) ·
[Stream'ler](#streamler) ·
[Yazma işlemleri](#yazma-işlemleri) ·
[Sorgular ve sayfalar](#sorgular-ve-sayfalar) ·
[Presence](#presence) ·
[Hatalar](#hatalar) ·
[Ayarlar](#ayarlar) ·
[Sınırlar](#sınırlar) ·
[Uyumluluk](#uyumluluk)

## Firestore mu, Realtime Database mi?

Yeni uygulamaların çoğu için [Cloud Firestore](https://firebase.google.com/docs/database/rtdb-vs-firestore)
seçin. Birden fazla alana göre filtreleyebilir, iki yönde sıralayabilir, bir dokümanı altındaki her şey
olmadan okuyabilir ve önceden planlamanız gereken sınırlar olmadan büyüyebilir.

Realtime Database'i şunlar için seçin:

- **Presence (kim çevrimiçi).** Bir cihazın bağlantısı koptuğunda sunucu bir şey yazabilir. Firestore bunu
  yapamaz.
- **Sürekli değişen küçük değerler**, örneğin bir imleç, bir konum ya da bir oyun. Her okuma ve yazma için
  değil, byte'lar için ödersiniz.

Birçok uygulama ikisini birlikte kullanır: veriler için Firestore'u, kimin çevrimiçi olduğunu göstermek için
Realtime Database'i.

## Hızlı başlangıç

Paketi ekleyin. Uygulamanızın ayrıca Realtime Database'i olan bir Firebase projesine ihtiyacı var. Kurulumu
[Firebase dokümantasyonu](https://firebase.google.com/docs/database/flutter/start) anlatıyor.

```sh
flutter pub add wonzy_firebase_database firebase_database firebase_core
```

Bir listenin nerede olduğunu, bir child'ın nasıl modele dönüştüğünü ve modelin nasıl geri yazıldığını
söyleyin:

```dart
import 'package:firebase_database/firebase_database.dart';
import 'package:wonzy_firebase_database/wonzy_firebase_database.dart';
```

```dart
final db = WonzyDatabase(FirebaseDatabase.instance);

final messages = DatabaseListRef<Message>(
  db,
  path: 'rooms/{roomId}/messages',
  keys: {'roomId': roomId},
  fromNode: (node) => Message(
    author: node.fields['author']! as String,
    text: node.fields['text']! as String,
  ),
  toValue: (message) => {
    'author': message.author,
    'text': message.text,
    'sentAt': ServerValue.timestamp,
  },
);
```

Sonra okuyun ve yazın:

```dart
switch (await messages.getPage(isDescending: true)) {
  case FireSuccess(:final data):
    print('${data.items.length} messages, more: ${data.hasMore}');
  case FireFailure(:final error):
    print('That did not work: ${error.code}');
}
```

Sayaç ya da ayar gibi tek bir değer için `DatabaseValueRef` kullanılır. `messages.child(key)` de bir tane
döndürür. Yukarıdaki `keys` gibi o da, key (anahtar) olamayacak bir değer için `ArgumentError` fırlatır. Key
bir linkten ya da kullanıcıdan geliyorsa önce `isDatabaseKey(key)` ile kontrol edin.

```dart
final topic = DatabaseValueRef<String>(
  db,
  path: 'rooms/{roomId}/topic',
  keys: {'roomId': roomId},
  fromNode: (node) => node.value as String,
  toValue: (topic) => topic,
);
```

`fromNode` bir `DatabaseNode` alır: `key`, `path`, `value` ve bir map'in child'larını adlarıyla veren `fields`.
`fromNode`'un fırlattığı şey, `parse` kodu ve yoluyla bir hata olur. `toValue` saklanacak şeyi döndürür: bir
`bool`, sayı, metin ya da bunlardan oluşan bir liste veya map. Onun fırlattığı şey `invalidArgument` olur ve
hiçbir şey gönderilmez. Veritabanının bu sırada neyi değiştirdiği [Sınırlar](#sınırlar) altında.

## Bütün çağrılar

| Bir `DatabaseListRef`'te | Ne döndürür? | |
|---|---|---|
| `getList()` | `List<T>` | Bütün child'lar, ya da bir [sorgununkiler](#sorgular-ve-sayfalar) |
| `getPage(...)` | `PageResult<T>` | Onlardan `limit` kadarı, `after` ile verilen sayfadan sonra, ileri ya da geri |
| `watchList()` | `List<T>` stream'i | Şimdi ve her değişiklikten sonra |
| `push(value)` | `PushReceipt` | Bir child ekler, `key`'ini de verir |
| `newKey()` | `String` | Sonra yazacağınız bir child için key. Çevrimdışıyken de çalışır |
| `child(key)` | `DatabaseValueRef<T>` | Tek bir child |

| Bir `DatabaseValueRef`'te | Ne döndürür? | |
|---|---|---|
| `get()` | `T?` | Değer, yoksa `null` |
| `watch()` | `T?` stream'i | Şimdi ve her değişiklikten sonra |
| `set(value)` | `DatabaseReceipt` | Bu yerdeki her şeyin yerine geçer |
| `update(changes)` | `DatabaseReceipt` | Tek tek alanları değiştirir. `null` bir alanı siler |
| `remove()` | `DatabaseReceipt` | Bu yerdeki her şeyi siler. Hiçbir şey yokken de başarılı olur |
| `runTransaction(change)` | `T?` | Sonrasında ne saklandığı |
| `setOnDisconnect(value)`, `removeOnDisconnect()`, `cancelOnDisconnect()` | `DatabaseReceipt` | Bkz. [Presence](#presence) |

Çağrılar bunu bir `DatabaseResult` içinde döndürür, yani `FireResult<T, DatabaseError>`'ın kısasında; stream'ler
her event için bir tane gönderir. Yalnızca `newKey()` ve `child(key)` değerini doğrudan döndürür. Bir referansın
`path`'i, bir child'ınkinin `key`'i de vardır. `WonzyDatabase`'te birden fazla yer için `update` ve genellikle
`false` ile başlayan bir `bool` stream'i olan `watchConnection` vardır. Her nesnede SDK'nınki de bulunur:
`nativeDatabase`, `nativeReference`, `nativeQuery`. Onların çağrıları exception fırlatır.

## Stream'ler

`watch` ve `watchList` veriyi hemen ve her değişiklikten sonra gönderir. Hata, stream'in hatası değil bir
event'tir. Böylece `StreamBuilder`'ın bakacağı tek bir şey olur:

```dart
StreamBuilder(
  stream: newest,
  builder: (context, snapshot) => switch (snapshot.data) {
    null => const Text('Loading'),
    FireFailure(:final error) => Text('Problem: ${error.code.name}'),
    FireSuccess(:final data) => Text('${data.length} messages'),
  },
)
```

Stream'i bir kez oluşturun, örneğin `initState` içinde; `build` içinde değil.

Bağlantı ve veri yokken SDK hiçbir şey söylemez. Bu yüzden `readTimeout` dolunca bir hata gelir, çevrimdışıyken
`unavailable`, yoksa `timeout`; cihaz çevrimiçi olunca da veri onu izler. Modele uymayan bir child'dan sonra da
stream devam eder. Rules onu reddederse hatadan sonra biter: kullanıcının izni olduğunda yeniden dinleyin.

## Yazma işlemleri

```dart
final written = await messages.push(message);
switch (written) {
  case FireSuccess(data: PushReceipt(isConfirmed: true)):
    print('Saved.');
  case FireSuccess(:final data):
    print('Queued as ${data.key}. It is sent when you are online.');
    final settled = await data.settled;
    print(settled.isSuccess ? 'Saved now.' : 'Rejected after all.');
  case FireFailure(:final error):
    print('Not written: ${error.code}');
}
```

Kuyruktaki bir yazma bu cihazın stream'lerinde hemen görünür. **Bellekte tutulur: uygulama yazma
gönderilmeden kapanırsa kaybolur.** Android, iOS ve macOS'ta SDK kuyruğu cihazda saklayabilir. Bunun için
başka hiçbir şey yapmadan önce şunu çağırın:

```dart
FirebaseDatabase.instance.setPersistenceEnabled(true);
```

Bunu web'de çağırmayın: orada exception fırlatır.

Bir `DatabaseReceipt`'te, yazma sunucudaysa `true` olan `isConfirmed` ve sunucunun kesin cevabı olan `settled`
vardır. Bir ekranı `settled` için bekletmeyin: cihaz çevrimiçi olana kadar sürer.

```dart
final child = messages.child(messageKey);
await child.update({'text': 'Hello', 'likes': ServerValue.increment(1)});
await child.remove();
```

`set` eski değerin tamamının yerine yenisini yazar, `update` tek tek alanları günceller, `remove` siler.
`db.update` birden fazla yere aynı anda yazar; ya hepsini ya hiçbirini:

```dart
final key = messages.newKey();
final result = await db.update({
  messages.child(key).path: {'author': 'Ada', 'text': 'Hi'},
  'rooms/$roomId/lastText': 'Hi',
  'drafts/ada/$roomId': null,
});
```

Başkalarının da değiştirdiği bir değeri değiştirmek için `update` içinde `ServerValue.increment` ya da bir
transaction kullanın:

```dart
final taken = await seats.runTransaction((free) {
  if (free == null || free == 0) throw const DatabaseAbort('sold out');
  return free - 1;
});
```

SDK bunu çoğu zaman önce, değeri henüz bilmezken, bir kez `null` ile çalıştırır. Bu yüzden `null` üzerine
yapılan bir abort hemen geçerli sayılmaz; önce sunucudaki değer kontrol edilir.

## Sorgular ve sayfalar

Sunucu tek bir şeye göre sıralar: bir alan, key ya da değerin kendisi.

```dart
final adults = messages.orderByChild('age', startAt: 18, limitToLast: 50);
final recent = messages.orderByKey(limitToLast: 50);
final best = scores.orderByValue(startAt: 100);
```

Her biri `getList`, `watchList` ve `getPage`'i olan bir `DatabaseQuery`'dir. Şunları alırlar:

| Parametre | Liste |
|---|---|
| `startAt`, `startAfter` | Bu değerle ya da hemen ondan sonra başlar |
| `endAt`, `endBefore` | Bu değerle ya da hemen ondan önce biter |
| `equalTo` | Yalnızca bu değer. `orderByKey`'de yoktur: `child(key)` kullanın |
| `limitToFirst`, `limitToLast` | Baştan ya da sondan en fazla bu kadar. `getPage` ile birlikte kullanılmaz |

```dart
final chess = clubs.orderByChild('kind', equalTo: 'chess', limitToFirst: 10);
final inTown = clubs.orderByChild('address/city', equalTo: 'Ankara');
```

Bir sorgunun bir başlangıcı, bir sonu ve bir limiti olur. `startAfter` ile birlikte `startAt`, başka bir sınırla
birlikte `equalTo` ve iki limit `invalidArgument` ile başarısız olur; `bool`, sayı ya da metin olmayan bir sınır
da. `null` olan bir sınır, sınır değildir: `equalTo: null` bütün child'ları döndürür. Alanı olmayanlar için
`endBefore: false` kullanın. Sıralama verilmezse liste key'e göre sıralanır. `push` için bu, cihazların key'leri
oluşturduğu sıradır.

[Sıra](https://firebase.google.com/docs/database/flutter/lists-of-data#data-order) şöyledir: değer yok,
`false`, `true`, sayılar, metinler ve en sonda map'ler. Eşit değerler key'e göre sıralanır. Azalan sıralama
yoktur ama sayfalar geriye doğru gidebilir:

```dart
final first = await messages.getPage(limit: 20, isDescending: true);
final second = await messages.getPage(
  limit: 20,
  isDescending: true,
  after: first.dataOrNull?.next,
);
```

Sohbet için key'e göre değil, sunucunun zamanına göre sıralayın. Bir cihazın kuyruğunda bekleyen mesajın
key'i, başkalarının çoktan yüklediği mesajlardan eskidir. Key'e göre sıralanırsa onların arasına yazılır ve
bir sonraki açılışa kadar kimse onu görmez. Bu yüzden:

1. `sentAt` gibi bir alana `ServerValue.timestamp` yazın. Mesaj ulaştığında değeri sunucu doldurur.
2. `orderByChild('sentAt')` sayfalarını geriye doğru yükleyin.
3. Elinizdeki en yeni mesajın zamanından itibaren `orderByChild('sentAt', startAt: …)` sorgusunu izleyin. O
   mesaj tekrar gelir, bu yüzden bildiğiniz key'leri atlayın.

[Örnek uygulama](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase_database/example)
bunu yapıyor.

Bir alana ya da değere göre sorgu, [Rules](https://firebase.google.com/docs/database/security/indexing-data)
içinde index ister. Index olmadan okuma hata verir, stream ise bütün listeyi indirir:

```json
"messages": { ".indexOn": ["age", ".value"] }
```

## Presence

Cihazın bağlantısı koptuğunda değeri sunucu yazar; uygulama durdurulduğunda ya da ağ kesildiğinde de. Bunu
yalnızca bir kez yapar. Bu yüzden talimatı her bağlantıdan sonra ve "online" demeden önce yeniden verin:

```dart
final subscription = db.watchConnection().listen((isConnected) async {
  if (!isConnected) return;
  final order = await presence.setOnDisconnect('offline');
  if (order.isSuccess) unawaited(presence.set('online'));
});
```

`removeOnDisconnect` bunun yerine değeri siler. `cancelOnDisconnect`, bu yer ve altındaki her şey için verilen
talimatları geri alır, örneğin kullanıcı çıkış yaptığında. Önce dinlemeyi bırakın, yoksa bir sonraki bağlantı
yeniden "online" yazar:

```dart
await subscription.cancel();
await presence.cancelOnDisconnect();
await presence.remove();
```

Sunucu kopan bir ağı yaklaşık bir dakika sonra fark eder. Talimat da bir yazma gibi kuyruğa girer. Rules onu
reddettiyse receipt'inin `settled` alanı bunu sonradan söyler. Android'de plugin sunucuyu beklemez: orada bir
talimatın receipt'i her zaman onaylı görünür, çevrimdışıyken de, Rules onu reddettiğinde de.

## Hatalar

| Kod | Ne oldu |
|---|---|
| `permissionDenied` | Rules reddetti. iOS ve macOS'ta index'i olmayan bir okuma da |
| `unauthenticated` | Kullanıcının token'ı artık geçerli değil |
| `unavailable` | Çevrimdışı ve veri cihazda yok. Transaction'da `timeout` olur |
| `timeout` | Zamanında cevap gelmedi. Bir transaction bundan sonra da uygulanabilir |
| `disconnected` | Bağlantı bir transaction sırasında koptu, transaction uygulanmış olabilir |
| `aborted` | Bir transaction başka yazmalara yenildi, bu uygulamanınkine de |
| `cancelled` | `purgeOutstandingWrites` yazmayı attı |
| `indexNotDefined` | Okuma için Rules'ta `.indexOn` gerekiyor |
| `invalidArgument` | Yanlış key, değer ya da sorgu. Hiçbir şey gönderilmedi |
| `parse` | Bir child modele uymuyor. Hangisi olduğunu `error.path` söyler |
| `abortedByCaller` | Transaction bir `DatabaseAbort` fırlattı. `error.reason`'a bakın |
| `unknown` | Diğer her şey. `error.cause`'a bakın |

`error.isUnexpected`, genellikle bug olanlar için `true` olur: `indexNotDefined`, `invalidArgument`, `parse` ve
`unknown`. iOS ve macOS'ta eksik bir index bunlardan değildir, çünkü kodu `permissionDenied`'dır. Bunları çökme
raporlarınıza gönderin:

```dart
final db = WonzyDatabase(
  FirebaseDatabase.instance,
  config: DatabaseConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

Bir `DatabaseError`'da `DatabaseErrorCode` değerlerinden biri olan `code`, biliniyorsa `path`, bir `DatabaseAbort`'un
`reason`'ı ve loglarınız için `message`, `cause` ve `stackTrace` vardır.

## Ayarlar

| `DatabaseConfig` ayarı | Varsayılan | Ne yapar? |
|---|---|---|
| `readTimeout` | 10 saniye | Bir okuma ya da transaction ne kadar bekler? Gösterecek bir şeyi olmayan bir stream bunu sürenin sonunda bir kez söyler ve devam eder |
| `writeTimeout` | 5 saniye | Bir yazma sunucuyu ne kadar bekler? Sonrasında kuyruğa girer, bu da bir başarıdır |
| `pageSize` | 20 | `limit` verilmeyen bir sayfadaki child sayısı |
| `onUnexpectedError` | Yok | `isUnexpected` olan her hatayı alır |

Çalışamayacak bir sayı `ArgumentError` fırlatır.

## Sınırlar

- **`setPersistenceEnabled(true)` ile bir okuma eski olabilir ve bunu hiçbir şey söylemez.** SDK, cihazda ne
  varsa onu döndürür; bu, listenin bir parçası olabilir. Ağ yokken de böyledir, **Rules okumayı
  reddettiğinde de.** Android, sunucunun cevabı üç saniyeden uzun sürdüğünde de bunu yapar. Bir sayfanın
  `isFromCache` alanı yalnızca bağlantı olmadığını söyler. Stream ise ret ile biter.
- **Yazdığınız her zaman okuduğunuz değildir.** `null`, boş liste ve boş map saklanmaz. Key'leri küçük tam
  sayılar olan bir map liste olarak geri gelir, `node.fields` bunu sizin yerinize halleder.
- **Ondalığı olmayan sayı `int`'tir.** `5.0`, her platformda ve 2^53'e kadar `5` olarak geri gelir. Ondalığı
  olabilecek bir sayıyı `(value as num).toDouble()` ile okuyun, asla `value as double` ile değil.
- **Bir okuma, yolunun altındaki her şeyi indirir.** Birlikte ihtiyaç duymadığınız verileri farklı yerlerde
  tutun.
- **Sıralama değeri map olan bir child'dan sonra yeni sayfa başlatılamaz.** Map ya da liste tutmayan bir
  alana göre sıralayın.
- **Windows'ta** SDK, `startAfter` ve `endBefore`'u `startAt` ve `endAt` gibi işler. Fazladan gelen child'lar
  burada atılır ama limite sayılır. Yani bir liste ya da sayfa, limitinden az child içerebilir. `next` yine
  de doğrudur.
- **Burada olmayanlar:** tek tek child event'leri, `keepSynced` ve priority'ler. SDK bir adım ötede:
  `nativeDatabase`, `nativeReference` ve `nativeQuery`. Orada bütün kusurlarıyla birlikte gelir.

Testler macOS'ta Realtime Database emülatörüne karşı çalışıyor. Android, web ve Windows'a özgü bilgiler
SDK'ların kaynak kodundan geliyor ve yalnızca stub'larla test edildi.

## Uyumluluk

Flutter 3.38.1 ve üstü, `firebase_database` 12.5.0'dan 13.x'e kadar, `firebase_core` 4.14.0'dan 5.x'e kadar.

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
