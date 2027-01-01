# Example

A list of clubs: load it page by page, add a club, tap it to add a member, delete it and undo
that. Turn the network off to see what a queued write looks like.

It uses the Firestore emulator and needs no Firebase project:

```sh
firebase emulators:start --project demo-wonzy-firebase --only firestore
flutter run -d macos
```

The repository has the files for macOS only. `flutter create --platforms=android,ios,web .`
adds the others. On iOS and Android the emulator has to be reachable from the device.

## Tests with the emulator

```sh
firebase emulators:exec --project demo-wonzy-firebase --only firestore \
  "flutter test integration_test/all_test.dart -d macos"
```

They cover what a fake cannot: real types and indexes, equal sort values across pages, 500
writes in a batch, writes that the Security Rules reject, and everything about being offline.
