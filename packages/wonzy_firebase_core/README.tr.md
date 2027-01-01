# wonzy_firebase_core

[English](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_core/README.md) | **Türkçe**

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
paketlerinin ortak kullandığı sonuç ve hata tipleri. Saf Dart'tır, içinde Firebase plugin'i yoktur. Bu
sayede tek bir Firebase ürünü isteyen uygulama diğerlerini kurmaz.

**Bu paketi sizin eklemeniz gerekmez.** Her paket kullandığı tipleri kendisi export eder:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';
```

## İçinde ne var?

| Tip | Ne işe yarar |
|---|---|
| `FireResult<T, E>` | Veri taşıyan bir `FireSuccess` ya da hata taşıyan bir `FireFailure`. Çağrılar exception fırlatmak yerine bunu döndürür |
| `FireError` | Her hatanın söylediği şeyler: SDK'nın mesajı, orijinal exception ve bunun bir bug olup olmadığı |
| `PageResult<T>`, `PageCursor` | Uzun bir listenin bir parçası ve sonraki parçanın nereden başladığı |

```dart
switch (result) {
  case FireSuccess(:final data):
    print('There are $data clubs.');
  case FireFailure(:final error):
    print('That did not work (${error.code.name}): ${error.message}');
}
```

## Yan paket yazmak

`FireError`'ı `code` adında bir enum'la extend edin ve hata verebilecek her çağrıdan `FireResult`
döndürün. `wonzy_firebase`'e değil bu pakete bağımlı olun: her bağımlılık kendi native kodunu bütün
uygulamalara taşır.

## Lisans

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Google ile bağlantılı değildir, Google
tarafından onaylanmamıştır.
