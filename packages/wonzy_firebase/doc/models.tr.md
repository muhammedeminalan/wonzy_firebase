# Modeller ve koleksiyonlar

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/models.md) | **Türkçe**

Bir koleksiyon, dokümanlarının nerede olduğunu ve onların sizin sınıfınıza nasıl çevrileceğini bilir.
Generator bunu annotation'lardan yazar. Generator olmadan birkaç satırı siz yazarsınız. Bu rehberlerdeki
geri kalan her şey ikisiyle de çalışır.

- [Örneklerin modeli](#örneklerin-modeli)
- [Bütün annotation'lar](#bütün-annotationlar)
- [Elle yazılan koleksiyon](#elle-yazılan-koleksiyon)
- [Adıyla alanlar](#adıyla-alanlar)
- [Elle yazılan tipli alanlar](#elle-yazılan-tipli-alanlar)
- [Yalnızca üretilen kodun kullandığı adlar](#yalnızca-üretilen-kodun-kullandığı-adlar)

## Örneklerin modeli

[Sorgular](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.tr.md)
ve
[Yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.tr.md)
bu sınıfları kullanır:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'club.g.dart';
```

```dart
enum Sport { chess, football, swimming }

@FireModel()
class Address {
  const Address({required this.city, this.street});

  final String city;
  final String? street;
}

@FireCollection('clubs', softDelete: true)
class Club {
  const Club({
    required this.name,
    this.id = '',
    this.sport = Sport.chess,
    this.memberCount = 0,
    this.rating,
    this.tags = const [],
    this.address,
    this.openedAt,
    this.createdAt,
  });

  final String id;
  @NotEmpty()
  @MaxLength(40)
  final String name;
  final Sport sport;
  @Min(0)
  @FireField(name: 'member_count')
  final int memberCount;
  final double? rating;
  final List<String> tags;
  final Address? address;
  final DateTime? openedAt;
  final DateTime? createdAt;
}

@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class ClubPost {
  const ClubPost({required this.slug, required this.title});

  @FireId()
  final String slug;
  final String title;
}
```

`dart run build_runner build` çalıştıktan sonra `fire.clubs` kulüplerin koleksiyonu, `fire.clubPosts(clubId:
id)` ise bir kulübün gönderilerinin koleksiyonudur.

## Bütün annotation'lar

| Annotation | Nereye? | Ne yapar? |
|---|---|---|
| `@FireCollection('clubs')` | Bir sınıfa | Koleksiyon yapar. `clubs/{clubId}/posts` gibi bir yol, bir dokümanın altındaki koleksiyondur |
| `softDelete: true` | | Dokümanlar silindi olarak işaretlenir ve geri alınabilir |
| `accessor: 'clubPosts'` | | Yolun son parçası uygun değilse `fire.`'dan sonraki ad |
| `times: FireTimes.created` | | Hangi zamanların [sizin yerinize yazılacağı](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.tr.md#sizin-yerinize-yazılan-alanlar) |
| `@FireModel()` | Bir sınıfa | Bir dokümanın içinde map yapar, örneğin `Address` |
| `@FireId()` | Bir `String`'e | Dokümanın id'si budur. Adı `id` olan bir alan için gerekmez |
| `@FireField(name: 'member_count')` | Bir alana | Firestore'daki adı |
| `@FireField(ignore: true)` | Bir alana | Ne okunur ne yazılır |
| `@Min(0)`, `@Max(5)` | Bir sayıya | Yazılabilecek en küçük ve en büyük değer |
| `@MaxLength(40)` | Metin, liste, set ya da map'e | Yazılabilen en büyük uzunluk |
| `@NotEmpty()` | Metin, liste, set ya da map'e | En az bir karakter, öğe ya da kayıt |

Bir alanın hangi tiplerde olabileceğini ve neyin ne zaman kontrol edildiğini
[generator](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md#modeller)
sayfası söyler. Neler ters gidebilir:

| Ne zaman? | Ne alırsınız? |
|---|---|
| Generator bir sınıfı kullanamıyor | Alanın adını söyleyen bir build hatası |
| Bütün bir doküman ya da bir güncellemede `set`'e verilen değer bir sınıra uymuyor | `invalidArgument` ile bir hata. Hiçbir şey gönderilmez. `increment`, `arrayUnion` ve `delete` kontrol edilmez, çünkü sonucu yalnızca sunucu bilir |
| Bir dokümanda varsayılan değeri olmayan ve `null` olamayan bir alan eksik ya da bir alanın tipi farklı | `parse` ile bir hata. Hangi doküman olduğunu `path` söyler |

```dart
final result = await fire.clubs.add(const Club(name: ''));
if (result case FireFailure(:final error)) {
  // invalidArgument: The field "Club.name" must not be empty.
  print('${error.code.name}: ${error.message}');
}
```

## Elle yazılan koleksiyon

Annotation'ı olmayan bir sınıf için, örneğin başka bir paketinki, koleksiyonu kendiniz tanımlayın:

```dart
final visits = CollectionRef<Visit>(
  fire,
  path: 'members/{memberId}/visits',
  ids: {'memberId': memberId},
  fromDoc: (doc) => Visit(
    id: doc.id,
    place: doc.data['place']! as String,
    at: doc.data['at']! as DateTime,
  ),
  toMap: (visit) => {'place': visit.place, 'at': visit.at},
);
```

`SoftDeleteCollectionRef` aynılarını alır ve soft delete yapabilir.

| Parametre | Nedir? |
|---|---|
| `path` | Dokümanların yeri |
| `ids` | Yoldaki adların id'leri. Böylece bir linkten gelen id asla başka bir koleksiyona götüremez |
| `fromDoc` | Bir `FireDoc`'tan modelinizi yapar. Exception fırlatırsa okuma `parse` ile başarısız olur |
| `toMap` | Yazılacak alanlar; id ve sizin yerinize yazılan alanlar olmadan |
| `cache` | [Dokümanları bellekte tutmak](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/setup.tr.md#dokümanları-bellekte-tutma) için bir `FireCache` |
| `times` | Bir `FireTimes`, varsayılanı iki zaman da |

Koleksiyon yolu olmayan bir yol, eksik bir id ve içinde `/` olan bir id `ArgumentError` fırlatır.

Bir `FireDoc`'ta `id`, yolun tamamı olan `path` ve alanların bulunduğu `data` vardır. İçindeki bütün
zamanlar `Timestamp` değil, UTC `DateTime` olarak gelir.

## Adıyla alanlar

Elle yazılan bir koleksiyonun tipli alanları yoktur. Alanlara bir `DocFields` ile ulaşırsınız: alanı adıyla
isteyin, nokta bir map'in içine girer.
[Sorgular](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/queries.tr.md)
ve
[Yazma](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/writes.tr.md)
rehberlerinde `c.name` ile yapılan her şey `f['name']` ile de çalışır:

```dart
final inHall = visits
    .where((f) => f['place'].isEqualTo('Hall') & f['tags'].contains('new'))
    .orderBy((f) => f['at'].descending());
final inIzmir = visits.where((f) => f['address.city'].isEqualTo('Izmir'));
final points = await inHall.sum((f) => f['points'].asNumber);
```

Bedeli şu: yanlış bir ad ya da başka tipte bir değer derleme hatası vermez. Sorgu hata vermez, yalnızca boş
sonuç döndürür. Her değeri saklandığı gibi verin, örneğin `f['sport'].isEqualTo(Sport.chess.name)`: burada
enum'unuzu ya da sınıfınızı kimse metne çevirmez. `sum` ve `average` bir sayı ister, `asNumber` bunun sözünü
verir. Böyle bir alanın adı `AnyFieldRef`'tir ve bütün değişiklikler onda da var: `set`, `delete`,
`increment`, `arrayUnion`, `arrayRemove` ve `serverTimestamp`.

Adının içinde nokta olan bir alanı, adlardan oluşan bir liste olarak yazın:

```dart
const site = FieldRef<String>(['web.site']);
final found = visits.where((_) => site.isEqualTo('example.com'));
```

## Elle yazılan tipli alanlar

Generator olmadan da tipli alanlarınız olabilir. Onun yazacağını siz yazın:

```dart
final class VisitFields extends TypedFields {
  const VisitFields();

  FieldRef<DateTime> get at => const FieldRef(['at']);
  FieldRef<int> get points => const FieldRef(['points']);
  FieldRef<Sport> get sport =>
      FieldRef(const ['sport'], encode: (sport) => sport.name);
  ListFieldRef<String, List<String>> get tags => ListFieldRef(const ['tags']);
}
```

```dart
final typed = TypedCollection<Visit, VisitFields>(
  fire,
  path: 'visits',
  fields: const VisitFields(),
  fromDoc: Visit.fromDoc,
  toMap: (visit) => visit.toMap(),
);
final busy = typed.where((v) => v.points.isGreaterThan(10));
```

`encode` bir değeri Firestore'un saklayabileceği bir şeye çevirir, burada bir enum değerinin adına.
`ListFieldRef` bunlara `contains`, `containsAny`, `arrayUnion` ve `arrayRemove` ekler, öğeleri için de
`encodeItem` alır. `TypedSoftDeleteCollection` aynısının soft delete'li halidir. `TypedFields`, dokümanın
id'si olan `documentId`'yi getirir.

## Yalnızca üretilen kodun kullandığı adlar

Bunları bir `.g.dart` dosyasında görürsünüz. Çağırmayın: generator ile birlikte, major bir sürümde
değişebilirler.

| Ad | Ne için? |
|---|---|
| `FireMapReader`, `FireValueReader` | Bir alanı okur ve hangisinin uymadığını söyler |
| `FieldRules` | `@Min`, `@Max`, `@MaxLength` ve `@NotEmpty` sınırları |
| `MapFieldRef` | Bir map'in içindeki alanlar, örneğin `c.address.city` |
| `wonzyCodegenV1` | Generator ile paket birbirine uymadığında derleyicinin bunu söylemesini sağlar |
