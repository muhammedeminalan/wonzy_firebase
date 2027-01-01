# Benchmarks

What the package costs in time, compared with plain `cloud_firestore`. These are all numbers of
three runs in a row, not the best ones.

| Operation | Run | cloud_firestore | wonzy_firebase | Difference |
|---|---|---|---|---|
| Get a document from the server | 1 | 916 µs | 912 µs | 0 % |
|  | 2 | 1.3 ms | 1.3 ms | 0 % |
|  | 3 | 906 µs | 949 µs | +5 % |
| Get a document from the cache of the SDK | 1 | 205 µs | 214 µs | +4 % |
|  | 2 | 208 µs | 216 µs | +4 % |
|  | 3 | 204 µs | 213 µs | +4 % |
| Get a document again, with `FireCache` | 1 | 202 µs | 3 µs | −99 % |
|  | 2 | 206 µs | 4 µs | −98 % |
|  | 3 | 201 µs | 3 µs | −99 % |
| Query 500 documents on the server | 1 | 108.7 ms | 109.4 ms | +1 % |
|  | 2 | 122.3 ms | 124.1 ms | +1 % |
|  | 3 | 104.6 ms | 105.5 ms | +1 % |
| Query 500 documents in the cache of the SDK | 1 | 94.7 ms | 95.7 ms | +1 % |
|  | 2 | 107.7 ms | 108.6 ms | +1 % |
|  | 3 | 90.8 ms | 92.3 ms | +2 % |
| Change one field and wait for the server | 1 | 1.8 ms | 1.8 ms | −3 % |
|  | 2 | 1.3 ms | 1.3 ms | +1 % |
|  | 3 | 1.3 ms | 1.3 ms | +1 % |

## How to read them

- Each time is the median of one call, from the call to the finished model.
- In every run the package costs about 9 µs more for one document from the cache, and 1 to 2 ms more
  for 500 documents.
- The differences for one document from the server and for a write are noise: they change between
  the runs, and go in both directions.
- `FireCache` is not a faster way to do the same. It answers from the memory of the app and does
  not ask the SDK at all, until its time is over or a write through the package changes the
  document. The other column is the cache of the SDK, the fastest that an app has without it.
- What takes long in a query takes as long without the package: it is the work of the SDK.

## How they were measured

The program is
[`benchmark/main.dart`](../packages/wonzy_firebase/example/benchmark/main.dart) in the example. It
does the same work twice: once as an app without this package would write it, including the code
that turns the map into a model, and once with the package.

- The two sides take turns, and the first place changes every time. So both get the same load of
  the computer.
- 20 calls before each measurement do not count.
- 300 calls for a document, 40 for a query of 500 documents, 200 for a write.
- A profile build on a Mac with an Apple M3 and 16 GB, macOS 27.3, against the Firestore emulator
  on the same computer. Other programs were running too.

What this does not show: a phone, the web, and a real project, where the network takes longer than
anything here. What the Firebase products add to the size of an app is in
[ADR-0006](adr/0006-companion-packages.md).

## Run it

```sh
cd packages/wonzy_firebase/example
firebase emulators:exec --project demo-wonzy-firebase --only firestore \
  "flutter run --profile -d macos -t benchmark/main.dart"
```
