# cloud_firestore_odm'den geçiş

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-odm.md) | **Türkçe**

[`cloud_firestore_odm`](https://pub.dev/packages/cloud_firestore_odm) repository'si Nisan 2026'dan beri arşivde.
Son generator'ı daha eski bir analyzer istediği için Flutter 3.50 ile çalışmıyor; bunu Ocak 2027'de denedik. Daha
önce ürettiği kod `cloud_firestore` 5 ile hâlâ çalışıyor.

`wonzy_firebase`, `cloud_firestore` 6.10 veya üstünü ister, ODM ise buna izin vermez. Yani ikisi aynı uygulamada
olamaz ve bütün koleksiyonları bir seferde taşırsınız. Dokümanlarınız olduğu gibi kalır.

## 1. Önce zaman alanlarınıza bakın

Firebase konsolunda `DateTime` içeren bir doküman açın.

- *Timestamp* ise sorun yok. `firestoreJsonConverters` kullanmışsınız.
- *String* ise `json_serializable` metin yazmış. O zaman alan burada da `String`'dir: `DateTime` onu okurken hata
  verir. Metni koruyun ya da dokümanları bir script ile değiştirin.

## 2. Modelleri değiştirin

Eskiden:

```dart no-test
@firestoreSerializable
class Club {
  Club({required this.id, required this.name, required this.memberCount}) {
    _$assertClub(this);
  }

  @Id()
  final String id;
  final String name;
  @Min(0)
  final int memberCount;
}

@Collection<Club>('clubs')
@Collection<Post>('clubs/*/posts')
final clubsRef = ClubCollectionReference();
```

Şimdi:

```dart
@FireCollection('clubs', softDelete: true)
class Club {
  const Club({required this.id, required this.name, required this.memberCount});

  @FireId()
  final String id;
  final String name;
  final int memberCount;
}
```

| ODM | wonzy_firebase |
|---|---|
| Bir değişken üzerinde `@Collection<Club>('clubs')` | Sınıf üzerinde `@FireCollection('clubs')` |
| `'clubs/*/posts'` | `'clubs/{clubId}/posts'` |
| `@Id()` | `@FireId()` |
| `@JsonKey(name: 'member_count')` | `@FireField(name: 'member_count')` |
| İç içe bir sınıf için `@JsonSerializable` | `@FireModel()` |
| `@Min`, `@Max` ve constructor'da `_$assertClub(this)` | `@Min`, `@Max`, `@MaxLength` ve `@NotEmpty`, constructor'da hiçbir şey |
| Bir `JsonConverter` | Kendi fonksiyonlarınızla `CollectionRef`, [README'deki](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#generator-kullanmadan) gibi |

ODM bir alanın sınırlarını nesne oluşturulurken, yani okurken de kontrol eder: bir sınırı aşan eski bir doküman
okunamaz. Burada sınırlar yazarken kontrol edilir ve çağrı `invalidArgument` ile hata verir.

`cloud_firestore_odm`'yi, generator'ını ve `build.yaml`'daki kısmını kaldırın. Başka sınıflar ihtiyaç
duyuyorsa `json_serializable` kalabilir. Sonra `wonzy_firebase`'i ve
[generator'ını](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_generator/README.tr.md)
ekleyin.

`softDelete: true` ile, bir sorgunun eski dokümanlarınızı bulması için onlarda `isDeleted` alanı olması gerekir.
Nasıl ekleneceğini
[cloud_firestore'dan geçiş](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/migrate-from-cloud-firestore.tr.md#2-soft-delete-alanını-ekleyin)
anlatıyor. Soft delete yoksa yapacak bir şey de yok.

## 3. Çağrıları değiştirin

| ODM | wonzy_firebase |
|---|---|
| `clubsRef.doc(id).get()` | `fire.clubs.get(id)` |
| `clubsRef.add(club)` | `fire.clubs.add(club)` |
| `clubsRef.doc(id).set(club)` | `fire.clubs.set(id, club)` |
| `clubsRef.doc(id).update(name: 'Go')` | `fire.clubs.update(id, (c) => [c.name.set('Go')])` |
| `clubsRef.doc(id).delete()` | `fire.clubs.hardDelete(id)` ya da `fire.clubs.softDelete(id, actorId: userId)` |
| `clubsRef.whereMemberCount(isGreaterThan: 10).get()` | `fire.clubs.where((c) => c.memberCount.isGreaterThan(10)).getList()` |
| `clubsRef.orderByName(descending: true)` | `fire.clubs.orderBy((c) => c.name.descending())` |
| `clubsRef.doc(id).snapshots()` | `fire.clubs.watch(id)` |
| `clubsRef.doc(id).posts` | `fire.posts(clubId: id)` |

Sorgu alan `FirestoreBuilder`, `FireBuilder` olur:

```dart
FireBuilder(
  query: fire.clubs.orderBy((c) => c.name.ascending()),
  builder: (context, clubs) => switch (clubs) {
    null => const Text('Loading'),
    FireSuccess(:final data) => Text('${data.length} clubs'),
    FireFailure(:final error) => Text(error.code.name),
  },
)
```

Tek bir doküman için `fire.clubs.watch(id)` ile `StreamBuilder` kullanın.

## 4. Farklı olanlar

- Bir çağrı snapshot değil, model ya da hata döndürür. Sunucu hayır dediğinde hiçbir şey exception fırlatmaz.
- Modelin ihtiyaç duyduğu bir alan dokümanda yoksa, dokümanın yolunu da içeren `parse` hatası döner.
- Çevrimdışıyken cevap boşsa, boş liste değil `unavailable` hatası döner.
- `createdAt` ve `updatedAt` sizin yerinize yazılır. Security Rules'unuz izin verilen alanları listeliyorsa onları
  ekleyin ya da `times: FireTimes.none` ile onlardan vazgeçin.
- `DateTime` UTC'dir. ODM yerel saati döndürüyordu.
- `select`'in karşılığı yoktur. Zaten hiçbir okumadan tasarruf ettirmiyordu.
