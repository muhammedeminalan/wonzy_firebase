# Example

A chat room: write a message, see who is online, and load older messages page by page. Turn the
network off to see what a queued message looks like.

It uses the Realtime Database emulator and needs no Firebase project:

```sh
firebase emulators:start --project demo-wonzy-database --only database
flutter run -d macos
```

The repository has the files for macOS only. `flutter create --platforms=android,ios,web .`
adds the others. On iOS and Android the emulator has to be reachable from the device.

## Tests with the emulator

```sh
firebase emulators:exec --project demo-wonzy-database --only database \
  "flutter test integration_test/all_test.dart -d macos"
```

They cover what a stub cannot: the order of values and keys, equal values across pages, a missing
index, writes that the Security Rules reject, two devices that count at the same time, and
everything about being offline.
