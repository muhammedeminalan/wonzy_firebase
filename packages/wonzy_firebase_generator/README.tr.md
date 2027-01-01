# wonzy_firebase_generator

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.md) | **Türkçe**

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
için kod üreteci. Annotation eklediğiniz Dart sınıflarından tipli Firestore koleksiyonları, filtreler ve
güncellemeler yazar.

**Bu sayfada:**
[Kurulum](#kurulum) ·
[Kullanım](#kullanım) ·
[Ne üretilir?](#ne-üretilir) ·
[Modeller](#modeller) ·
[Security Rules](#security-rules) ·
[Sınırlar](#sınırlar) ·
[Build seçenekleri](#build-seçenekleri) ·
[Build süresi](#build-süresi)

## Kurulum

```sh
flutter pub add wonzy_firebase dev:wonzy_firebase_generator dev:build_runner
```

`wonzy_firebase` ile `wonzy_firebase_generator`'ın aynı minor sürümünü kullanın. Üretilen kod, uymadığı
bir runtime ile derlenmez. Dart 3.10 veya üstü gerekir.

## Kullanım

Bir sınıfa annotation ekleyin:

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

Generator'ı bir kez çalıştırın ya da dosyaları izlemesini sağlayın:

```sh
dart run build_runner build
dart run build_runner watch
```

Koleksiyonu kullanın:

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

Yanlış tipte bir değer ya da alanın tipinin desteklemediği bir değişiklik derlenmez.

## Ne üretilir?

| Ne için | Ad | Nedir |
|---|---|---|
| `@FireCollection` eklenmiş `Club` | `ClubCollection` | Koleksiyon. `ClubCollection(fire, cache: ...)` dokümanları bellekte tutar |
| | `fire.clubs` | Koleksiyonun cache'siz hali |
| | `ClubFields` | Filtre, sıralama ve güncellemeler için alanlar |
| `@FireModel` eklenmiş `Address` | `address.toFireMap()`, `AddressFireModel.fromFireMap(map)` | Firestore'un sakladığı map ve ondan geri dönüş |
| | `AddressFieldRef` | Map'in içindeki alanlar: `c.address.city` |

Kod, diğer generator'ların da kullandığı `.g.dart` part dosyasına yazılır. Tek varyantlı `freezed`
sınıfları da, aynı sınıf üzerindeki `json_serializable` da çalışır.

## Modeller

- Her alan için, adsız constructor'da aynı adlı bir parametre gerekir.
- `id` adlı bir `String`, doküman id'sidir. Başka adlı bir alanı `@FireId()` ile işaretleyin. Filtreler
  id'ye `documentId` der.
- Bir alan eksikse ya da başka bir tipteyse okuma hata verir. Eski dokümanlar varken yeni bir alana
  varsayılan değer ya da `null` kabul eden bir tip verin.
- `createdAt` ve `updatedAt` okunur ama model tarafından asla yazılmaz: onları paket yazar.
  `@FireCollection(times: FireTimes.created)` ya da `FireTimes.updated` o zamanı yazar ve diğerini size bırakır,
  `FireTimes.none` ise ikisini de.
  `softDelete: true` ile aynı şey `isDeleted`, `deletedAt` ve `deletedBy` için de geçerlidir.
  `int createdAt` gibi başka bir tip build hatasıdır. Generator `FireConfig`'in verdiği adları bilmez,
  yani bu kural adları değiştirdiğinizde de geçerlidir.
- `@FireField(name: 'member_count')` saklanan adı değiştirir. İçinde nokta olsa bile bu tek bir addır.
- `@FireField(ignore: true)` alanı dışarıda bırakır. Parametresinin varsayılan bir değeri ya da `null`
  kabul eden bir tipi olmalıdır.

- `null` olan ya da bulunmayan bir map'in içindeki değişiklik, örneğin `c.address.city.set('Ankara')`,
  yalnızca bu alanı içeren bir map oluşturur. Model daha fazlasını istiyorsa önce `address`'in tamamını
  yazın.

### Tipler

| Tip | Nasıl saklanır |
|---|---|
| `String`, `int`, `double`, `num`, `bool` | Olduğu gibi |
| `DateTime` | Timestamp olarak. UTC olarak geri gelir |
| Enum | Değerin adı olarak |
| `GeoPoint`, `Blob`, `DocumentReference<Map<String, dynamic>>` | Olduğu gibi. Bunlar için `cloud_firestore`'u import edin |
| `@FireModel()` eklenmiş bir sınıf | Map olarak |
| `List<T>`, `Set<T>` | Liste olarak |
| `Map<String, T>` | Map olarak |

Hepsi nullable olabilir; liste, set ya da map içinde de.

### Alt koleksiyonlar

Üst dokümanların id'leri yolun içinde adıyla belirtilir. Bunlar zorunlu parametre olur:

```dart
@FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
class ClubPost { ... }

final posts = await fire.clubPosts(clubId: id).getList();
```

`accessor` verilmezse yolun son parçası ad olur, burada `fire.posts(clubId: id)`.

### Alan sınırları

```dart
@NotEmpty()
@MaxLength(40)
final String name;

@Min(1)
@Max(5)
final int? stars;
```

| Annotation | Ne için | Neye izin verir |
|---|---|---|
| `@Min(1)`, `@Max(5)` | `int`, `double`, `num` | Sınırın kendisi de geçerlidir |
| `@MaxLength(40)` | `String`, `List`, `Set`, `Map` | En fazla 40 karakter, eleman ya da kayıt |
| `@NotEmpty()` | `String`, `List`, `Set`, `Map` | En az bir tane. Yalnızca boşluktan oluşan metin boş sayılmaz |

Bir sınırı aşan yazma hiçbir şey göndermez. `FirestoreErrorCode.invalidArgument` ile hata verir ve mesaj
alanın adını söyler, değerini söylemez: `The field "Club.name" must have a length of at most 40.`

> **Bu, verinizi korumaz.** Uygulamanızın kullanıcısına yardım eder: cevabı hemen ve çevrimdışıyken de
> alır. Firestore'a uygulamanız olmadan da herkes yazabilir, bu yüzden her sınırı Security Rules'ta
> tekrarlayın.

- Kontrol edilenler: içindeki bütün modellerle birlikte (liste ve map'lerdekiler dahil) tam dokümanlar,
  bir güncellemedeki `set` ve `arrayUnion`'ın eklediği modeller.
- Kontrol edilmeyenler: sonucunu yalnızca sunucunun bildiği değişiklikler, yani `increment` sonrası sayı
  ile `arrayUnion` ya da `arrayRemove` sonrası liste uzunluğu. `@NotEmpty()` bir alanı dokümandan silen
  `delete()` de kontrol edilmez.
- Sınır, kod üretilirken bilinen bir sayıdır. `kDebugMode`'a ya da `--dart-define`'a bağlı bir sabit, o
  andaki değerini korur; uygulamanın neyle derlendiği bunu değiştirmez.
- `null` hiçbir sınırı aşmaz.
- Sınırdan eski dokümanlar okunabilir, bulunabilir ve güncellenebilir. Böyle bir dokümanı bütün olarak
  yazmak, değerleri düzelene kadar hata verir.
- Bir karakter, `String.length`'teki gibi bir UTF-16 kod birimidir: emoji iki ya da daha fazla sayılır.
  Firestore emülatörü Security Rules'taki `size()` için aynı şekilde saydı. Security Rules referansı
  yalnızca "characters" diyor.
- Girdiyi formunuzda da kontrol edin. Yazma aşamasına ulaşan yanlış bir değer bug sayılır ve
  `FireConfig.onUnexpectedError`'a bildirilir.

## Security Rules

Security Rules hiçbir şeyi import edemez, bu yüzden modelin alanları orada ikinci kez yazılır. Bunu
`rules` komutu yapar: kendi dosyanızın işaretli bloklarına yazar. İki işareti de, koşullarınızın
fonksiyonu çağırabileceği bir yere koyun:

```
// wonzy:begin users
// wonzy:end users
```

Bir modeli değiştirdikten sonra komutu, modellerin bulunduğu pakette çalıştırın:

```sh
dart run wonzy_firebase_generator:rules --file=firestore.rules
```

Komut, fonksiyonu bloğun içine yazar. Aşağıda bu sınıf için tam bir dosya var. Kullanıcılar kendi
dokümanlarını değiştirebilir ama rollerini değiştiremez:

```dart
@FireCollection('users', softDelete: true)
class User {
  const User({required this.name, this.role = 'member'});

  final String name;
  final String role;
}
```

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // wonzy:begin users
    function usersFields() {
      return [
        'name',
        'role',
        'createdAt',
        'updatedAt',
        'isDeleted',
        'deletedAt',
        'deletedBy'
      ];
    }
    // wonzy:end users

    match /users/{userId} {
      function isOwner() {
        return request.auth != null && request.auth.uid == userId;
      }

      // Only for update: a new document has no resource.data.
      function changes() {
        return request.resource.data.diff(resource.data).affectedKeys();
      }

      allow create: if isOwner()
        && request.resource.data.keys().hasOnly(usersFields())
        && request.resource.data.role == 'member'
        && request.resource.data.isDeleted == false
        && request.resource.data.deletedAt == null
        && request.resource.data.deletedBy == null;

      allow update: if isOwner()
        && changes().hasOnly(usersFields())
        && !changes().hasAny(['role', 'isDeleted', 'deletedAt', 'deletedBy']);
    }
  }
}
```

**Liste tek başına hiçbir şeyi korumaz.** Bir dokümanda hangi alanların olabileceğini söyler; `role` ve
`isDeleted` da bunların arasındadır. Bu yüzden her koşula iki parça daha gerekir:

1. Kimin yazabileceği, burada `isOwner()`.
2. Yalnızca bir sunucunun ya da yöneticinin değiştirebileceği alanlar: güncellemede `hasAny`, yeni
   dokümanda ilk değer. Kullanıcılar kendi dokümanlarını silip geri getirebilecekse soft delete
   alanlarını `hasAny`'nin dışında bırakın.

`changes()` yalnızca güncellemenin değiştirdiklerini içerir. Yani bir dokümanda daha fazla alan olabilir,
örneğin bir Cloud Function'ın yazdıkları, ve uygulama onlara yine de dokunamaz. Bu alanları listeye
eklemeyin. `create` koşulunda kullanılan `changes()` her dokümanı reddeder.

Tipler ve değerler de kontrol edilmez. Bu örneğin izin vermediği her şey, okuma dahil, reddedilir.

Bloklar hakkında:

- Bloğun adı Dart'taki accessor'ın adıdır: `fire.clubPosts(clubId: id)` için `clubPosts`. Bloğu olmayan
  bir koleksiyon için komut ne yapıştıracağınızı gösterir.
- Liste `wonzy_firebase`'in yazdığı bütün alanları içerir: modelin saklanan adları ve paketin kendisinin
  yazdığı alanlar. Id, dışarıda bırakılan alanlar ve map içindeki adlar listede yoktur.
- Yalnızca işaretlerin arasındaki metin değişir. Bir blokta kendi fonksiyonundan başka bir şey varsa,
  işaretlerden biri eksikse ya da bir metin yalnızca işarete benziyorsa (`/// wonzy:begin users` gibi),
  komut durur ve dosyaya dokunmaz.
- Dosya tek adımda değiştirilir, yani bir hata dosyayı yarım bırakamaz. Bunun için komutun aynı klasörde
  dosya oluşturma iznine ihtiyacı vardır.

### Adı değiştirilmiş meta alanlar

`FireConfig`'inizdeki `MetaFields` bir adı değiştiriyorsa bunu komuta verin. Her seçenek bir alan içindir:

```sh
dart run wonzy_firebase_generator:rules --file=firestore.rules \
  --meta-field=createdAt=created_at --meta-field=updatedAt=updated_at
```

Komut `lib/` içinde `MetaFields` arar ve oradaki bir ad verilmediyse hata verir. Birden fazla config varsa,
dosyanın ait olduğu veritabanının adlarını verin. `--meta-field=createdAt=createdAt` varsayılan adı
belirtir.

Komut başka bir paketteki `FireConfig`'i göremez ve sabit olmayan bir adı okuyamaz. Verdiğiniz ama hiçbir
sabitin doğrulamadığı bir ad için uyarı yazar.

### CI'da

`--check` ile komut hiçbir şeyi değiştirmez. Bir blok modellere uymuyorsa farkı yazar ve hata verir:

```
firestore.rules is not up to date.

Line 4, block `users`:
  - 'nick'
  + 'name'
```

GitHub Actions için, Flutter kurulduktan sonra:

```yaml
- run: flutter pub get
- name: Security Rules fit the models
  run: dart run wonzy_firebase_generator:rules --file=firestore.rules --check
```

Komut üretilmiş koda ihtiyaç duymaz, yani `build_runner`'dan önce çalışabilir. `--check` olmadan hangi
`--meta-field` seçeneklerini kullanıyorsanız burada da aynılarını kullanın. Bir komut bir dosyayı kontrol
eder: iki kez `--file` vermek hatadır, her dosya için ayrı bir adım ekleyin.

Komut blokları karşılaştırır, koşullarınızı değil: fonksiyonu çağırıp çağırmadıklarını göremez. Bloğu
olmayan bir koleksiyon yalnızca not olarak yazılır.

| Çıkış kodu | Anlamı |
|---|---|
| 0 | Bütün bloklar modellere uyuyor |
| 1 | Dosyada blok yok ya da `--check` bir fark buldu |
| 64 | Komut satırı yanlış |
| 65 | Dosyada ya da bir modelde hata var, adı değiştirilmiş bir meta alan verilmemiş ya da bir dosya kullanılamıyor. Hiçbir şey yazılmadı |

## Sınırlar

Bunlar build hatasıdır. Hata alanın adını söyler ve bir çözüm önerir:

- başka herhangi bir tip: `dynamic`, record ya da `@FireModel()` eklenmemiş bir sınıf gibi. Özel
  converter yoktur
- doğrudan liste içinde liste: Firestore bunu saklayamaz
- private olan, tip parametresi alan, miras alınmış alanları olan ya da adsız constructor'ı olmayan bir
  sınıf
- birden fazla varyantı olan bir sınıf (`freezed` union'ı gibi) ya da bir alt sınıfa yönlendiren factory.
  Enum'u olan tek bir sınıf kullanın
- yukarıdaki tablodaki bir adın kütüphanede zaten bulunması ya da bir alanın tipiyle birlikte prefix'siz
  import edilmesi; ayrıca üretilen kodun ihtiyaç duyduğu bir adı taşıyan model, örneğin `Map`, `Typed`
  ya da `Fire`
- üretilen alanların bir üyesiyle aynı adı taşıyan alan, örneğin bir `@FireModel()` içinde `set`. Adı
  Dart'ta değiştirin, saklanan adı `@FireField(name: 'set')` ile koruyun
- o sınırı alamayan bir tipe konan sınır, örneğin `String` üzerinde `@Min`; ya da yazmanın içermediği bir
  alana konan sınır, örneğin doküman id'si
- `WonzyFire`'ın bir üyesiyle ya da aynı kütüphanedeki başka bir koleksiyonla aynı adı taşıyan accessor

Alt sınıftan bir nesne, yalnızca annotation eklenmiş sınıfın alanlarıyla saklanır. Gövdesi olan bir
factory'nin ya da kendi kodunuzun böyle bir nesne oluşturduğunu generator göremez.

Generator her seferinde tek bir kütüphane görür. İki kütüphanede aynı accessor varsa, ikisinin de import
edildiği ve adın kullanıldığı yerde Dart "ambiguous extension member" hatası verir. Birinde `accessor:`
belirtin.

`rules` komutu tek bir paketin modellerini okur, yani bir Security Rules dosyasında birden fazla paketin
koleksiyonları için blok olamaz.

Bir `@FireModel()` sınıfını `show` ile import ediyorsanız üretilen adları da gösterin:
`show Address, AddressFieldRef, AddressFireModel`.

## Build seçenekleri

Yoktur. Modelleri yalnızca bazı klasörlerde aramak için, ki buna nadiren ihtiyaç olur, uygulamanızın
`build.yaml` dosyasını kullanın:

```yaml
targets:
  $default:
    builders:
      wonzy_firebase_generator:wonzy_firebase:
        generate_for:
          - lib/models/**.dart
```

## Build süresi

Her birinde sekiz ya da dokuz alanlı bir koleksiyon ve bir `@FireModel()` bulunan 20 kütüphaneyle, Apple M3
üzerinde, Dart 3.14 ve `build_runner` 2.17.2 ile ölçüldü:

| Build | Süre | Bunun generator'a ait kısmı |
|---|---|---|
| Builder'ları derleyen ilk build | 15 sn | 0,4 – 1,1 sn |
| Bir modeli değiştirdikten sonra | 0,9 sn | 0,3 sn |
| Değişiklik olmadan | 0,5 sn | 0 sn |

Bir değişiklikten sonra generator, değişen kütüphane ve onu import edenler için çalışır. Yalnızca içeriği
farklı olan dosyalar yazılır.

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
