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

**On this page:**
[What is in it](#what-is-in-it) ·
[Read a result](#read-a-result) ·
[What every error tells](#what-every-error-tells) ·
[A page of a list](#a-page-of-a-list) ·
[Write a companion package](#write-a-companion-package)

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

## Read a result

A `switch` as above handles both cases, and the analyzer says so when one is missing. Often less is
enough:

```dart
if (!result.isSuccess) print('That did not work.');
final count = result.dataOrNull ?? 0;
final code = result.errorOrNull?.code;
```

| Member of `FireResult` | Returns |
|---|---|
| `isSuccess` | Whether it worked |
| `dataOrNull` | The data, or `null` after a failure. Data can be `null` too: a document that does not exist is a success. Use `isSuccess` or a `switch` to tell them apart |
| `errorOrNull` | The error, or `null` after a success |
| `fold` | One value made from either case |
| `map` | The result with other data. A failure stays as it is |
| `flatMap` | The same, for a next step that can fail too, with the same type of error |

```dart
final text = result.fold(
  onSuccess: (clubs) => '$clubs clubs',
  onFailure: (error) => 'No clubs: ${error.code.name}',
);
final isLarge = result.map((clubs) => clubs > 100);
final perTown = result.flatMap(divideByTowns);
```

What your functions throw is not caught. `flatMap` is in the extension `FireResultChaining`, so its
file needs the import of the package. `FireSuccess` has the `data`, and `FireFailure` the `error`. Two
successes with the same types and equal data are equal. So write the types in a test: `const
FireSuccess<int, ClubError>(3)`. For a list, compare `dataOrNull`.

Each package has a short name for its results, such as `FirestoreResult<T>` for
`FireResult<T, FirestoreError>`.

## What every error tells

| Member of `FireError` | Returns |
|---|---|
| `message` | A text from the SDK or from the package, or `null`. For logs: it is not translated, and can hold a path or an address |
| `cause` | What was thrown, by the SDK or by a function of yours, or `null` when a package found the problem by itself. It can hold data of a user |
| `stackTrace` | Where that was thrown |
| `isUnexpected` | `true` for what looks like a bug. `false` for what happens in normal use, such as being offline. Send the first ones to your crash reporting. Where an SDK does not tell the two apart, it is `true` |

The error of each product adds a `code`, an enum to `switch` on. End the `switch` with `_`, because a
minor version can add codes.

## A page of a list

| Member of `PageResult` | Returns |
|---|---|
| `items` | The items, in the order of the list |
| `next` | A `PageCursor` for the next page, or `null` after the last one. Give it to the same call again, but only when there is one: `null` reads the first page |
| `hasMore` | Whether there is a next page |
| `isFromCache` | The server did not answer. Some items can be missing |

A test can make a page by itself: `PageResult(items: ['Chess'])`.

## Write a companion package

Extend `FireError` with an enum `code`, and return `FireResult` from every call that can
fail. Depend on this package, not on `wonzy_firebase`: a dependency brings its native code into
every app.

```dart
enum ClubErrorCode { offline }

final class ClubError extends FireError {
  const ClubError(this.code, {this.message, this.cause, this.stackTrace});

  final ClubErrorCode code;

  @override
  final String? message;

  @override
  final Object? cause;

  @override
  final StackTrace? stackTrace;

  @override
  bool get isUnexpected => false;
}

FireResult<int, ClubError> countClubs({required bool isOnline}) => isOnline
    ? const FireSuccess(3)
    : const FireFailure(
        ClubError(ClubErrorCode.offline, message: 'There is no network.'),
      );
```

A cursor for your pages extends `PageCursor` and holds what the next call needs:

```dart
final class ClubCursor extends PageCursor {
  const ClubCursor(this.lastName);

  final String lastName;
}
```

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
