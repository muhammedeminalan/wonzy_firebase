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

Bağlantı ve veri yokken SDK hiçbir şey söylemez. Bu yüzden `readTimeout` dolunca bir hata gelir, cihaz
çevrimiçi olunca da veri onu izler.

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

Her birinde `getList`, `watchList` ve `getPage` vardır. Sıralama verilmezse liste key'e göre sıralanır. `push`
için bu, cihazların key'leri oluşturduğu sıradır.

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

Sunucu kopan bir ağı yaklaşık bir dakika sonra fark eder. Talimat da bir yazma gibi kuyruğa girer. Rules onu
reddettiyse receipt'inin `settled` alanı bunu sonradan söyler. Android'de plugin bunu hiçbir zaman söylemez.

## Hatalar

| Kod | Ne oldu |
|---|---|
| `permissionDenied` | Rules reddetti. iOS ve macOS'ta index'i olmayan bir okuma da |
| `unauthenticated` | Kullanıcının token'ı artık geçerli değil |
| `unavailable` | Çevrimdışı ve veri cihazda yok |
| `timeout` | Zamanında cevap gelmedi. Bir transaction bundan sonra da uygulanabilir |
| `disconnected` | Bağlantı bir transaction sırasında koptu, transaction uygulanmış olabilir |
| `aborted` | Bir transaction başka yazmalara yenildi |
| `cancelled` | `purgeOutstandingWrites` yazmayı attı |
| `indexNotDefined` | Okuma için Rules'ta `.indexOn` gerekiyor |
| `invalidArgument` | Yanlış key, değer ya da sorgu. Hiçbir şey gönderilmedi |
| `parse` | Bir child modele uymuyor. Hangisi olduğunu `error.path` söyler |
| `abortedByCaller` | Transaction bir `DatabaseAbort` fırlattı. `error.reason`'a bakın |
| `unknown` | Diğer her şey. `error.cause`'a bakın |

`error.isUnexpected`, genellikle bug olanlar için `true` olur. Bunları çökme raporlarınıza gönderin:

```dart
final db = WonzyDatabase(
  FirebaseDatabase.instance,
  config: DatabaseConfig(
    onUnexpectedError: (error) => report(error, error.stackTrace),
  ),
);
```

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
