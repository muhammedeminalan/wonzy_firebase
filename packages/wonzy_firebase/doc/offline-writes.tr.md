# Çevrimdışı yazma

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/offline-writes.md) | **Türkçe**

Firestore yazmaları cihazda saklar ve gönderebildiğinde gönderir. Bekleyen bir yazma hata değildir, ama sunucuya
kaydedilmiş de değildir. Bu paket size hangisi olduğunu söyler.

Örneklerdeki `clubs`,
[README'deki](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md#hızlı-başlangıç)
`SoftDeleteCollectionRef<Club>`'dır.

## Üç sonuç

```dart
switch (await clubs.update(clubId, (f) => [f['name'].set('Go')])) {
  case FireSuccess(data: WriteReceipt(status: WriteStatus.confirmed)):
    print('Saved.');
  case FireSuccess():
    print('Saved on this device. It is sent when the device is online.');
  case FireFailure(:final error):
    print('That did not work: ${error.code.name}');
}
```

Çağrı, sunucuyu `FireConfig.writeTimeout`'un söylediği kadar bekler; değiştirmezseniz 5 saniye. O zamana kadar
cevap gelmezse yazma `queued` olur. Yani hiçbir yazma uygulamanızı bekletmez ve hiçbiri `timeout` döndürmez.

Uygulamanız kuyruktaki bir yazmayı hemen görür: bu cihazdaki `get`, sorgular ve stream'ler onu içerir.

## Sunucu sonradan hayır derse

Kuyruktaki bir yazma yine de reddedilebilir, örneğin Security Rules'unuz tarafından. Firestore o zaman onu cihazda
geri alır. Bunu size `settled` söyler:

```dart
final saved = await clubs.add(const Club(name: 'Chess'));
if (saved case FireSuccess(data: final receipt)) {
  unawaited(
    receipt.settled.then((answer) {
      if (!answer.isSuccess) showError('The club could not be saved.');
    }),
  );
}
```

`settled`'ın zaman sınırı yoktur: çevrimdışıyken, cihaz yeniden çevrimiçi olana kadar bekler. Bir ekranı
onun için bekletmeyin. Uygulama önce kapanırsa cevap kimseye ulaşmaz. Ama SDK verilerini cihazda saklıyorsa
yazma, uygulamanın bir sonraki çalışmasında yine gönderilir.

| Platform | Uygulama kapanınca kuyruktaki yazmaları saklar mı? |
|---|---|
| Android, iOS, macOS | Evet, persistence'ı kapatmadıysanız |
| Web | Hayır, persistence'ı açmadıysanız |

## Çevrimdışıyken farklı olanlar

| Çağrı | Çevrimdışı |
|---|---|
| `add`, `set`, `update`, `softDelete`, `restore`, `hardDelete` | `queued` |
| Olmayan bir dokümana `update`, `softDelete`, `restore` | `queued`, sonra `settled` içinde `notFound` |
| `runBatch` | Bütün olarak `queued` |
| `updateAll` ve bir sorguya yapılan diğer yazmalar | Hata verir: önce dokümanların bulunması gerekir |
| `runTransaction` | Hata verir: en yeni dokümanlara ihtiyacı var |

Bir sayıyı artırmak için transaction yerine `increment`'i tercih edin. Çevrimdışıyken de çalışır ve hiçbir
değişikliği kaybetmez:

```dart
await clubs.update(clubId, (f) => [f['members'].increment(1)]);
```

## Okumalar

Bir okuma sunucuya sorar, olmazsa cihazın bildiğine döner. `ReadPolicy` bunu değiştirir:

```dart
final now = await clubs.getList(policy: ReadPolicy.cacheFirst);
```

| Policy | Kime sorar | Maliyeti |
|---|---|---|
| `serverFirst`, varsayılan | Sunucuya, sonra cache'e | Okuma |
| `serverOnly` | Sunucuya | Okuma |
| `cacheFirst` | Cache'e, o hiçbir şey bilmiyorsa sunucuya | Çoğu zaman ücretsiz |
| `cacheOnly` | Cache'e | Ücretsiz |

"Cache'te yok" asla "böyle bir doküman yok" diye bildirilmez. Kodu `unavailable`'dır. Böylece cihaz yalnızca
çevrimdışıyken bir kullanıcıya dokümanının silindiğini söylemezsiniz.

Bir stream cihazın bildiğiyle başlar ve sunucunun gönderdiğiyle sürer. Bir sayfa ya da canlı liste nereden geldiğini
`isFromCache` ile söyler.
