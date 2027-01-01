# wonzy_firebase_core

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_core/README.tr.md)

The result and error types that the packages of
[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/tree/main/packages/wonzy_firebase)
share. It is pure Dart and has no Firebase plugin, so an app that only wants one Firebase
product does not install the others.

**You do not need to add this package.** Each package exports the types that it uses:

```dart
import 'package:wonzy_firebase/wonzy_firebase.dart';
```

## What is in it

| Type | What it is |
|---|---|
| `FireResult<T, E>` | A `FireSuccess` with data or a `FireFailure` with an error. Calls return it instead of throwing |
| `FireError` | What every error tells: the message of the SDK, the original exception, and whether it is a bug |
| `PageResult<T>`, `PageCursor` | A part of a longer list, and where the next part starts |

```dart
switch (result) {
  case FireSuccess(:final data):
    print('There are $data clubs.');
  case FireFailure(:final error):
    print('That did not work (${error.code.name}): ${error.message}');
}
```

## Write a companion package

Extend `FireError` with an enum `code`, and return `FireResult` from every call that can
fail. Depend on this package, not on `wonzy_firebase`: a dependency brings its native code into
every app.

## Türkçe

[`wonzy_firebase`](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/README.tr.md)
paketlerinin ortak kullandığı sonuç ve hata tipleri. Saf Dart'tır, içinde Firebase plugin'i yoktur.

**Bu paketi sizin eklemeniz gerekmez.** Her paket kullandığı tipleri kendisi export eder. Bir sonuç böyle
okunur:

```dart
switch (result) {
  case FireSuccess(:final data):
    print('There are $data clubs.');
  case FireFailure(:final error):
    print('That did not work (${error.code.name}): ${error.message}');
}
```

Devamı [Türkçe sayfada](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase_core/README.tr.md).

## License

[MIT](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/LICENSE). Not affiliated
with or endorsed by Google.
