# Files

**English** | [Türkçe](https://github.com/muhammedeminalan/wonzy_firebase/blob/main/packages/wonzy_firebase/doc/files.tr.md)

```dart
import 'package:firebase_storage/firebase_storage.dart';
import 'package:wonzy_firebase/storage.dart';
```

```dart
final storage = WonzyStorage(
  FirebaseStorage.instance,
  config: const StorageConfig(
    uploadPolicy: StorageUploadPolicy(
      maxBytes: 5 * 1024 * 1024,
      allowedContentTypes: {'image/jpeg', 'image/png'},
    ),
  ),
);
```

The policy refuses a file before anything is sent, which saves the user time. Somebody who does not
use your app does not meet it: only Security Rules protect the bucket, so have the same limits
there.

`storage.dart` is an import of its own, so an app without it has less code. The plugin
`firebase_storage` is still a dependency of every app that uses this package.

## Upload

```dart
final upload = storage.uploadBytes(
  'users/$userId/avatar.jpg',
  bytes,
  contentType: 'image/jpeg',
);
upload.states.listen((state) => print('${(state.fraction * 100).round()} %'));

final text = switch (await upload.result) {
  FireSuccess() => 'Saved.',
  FireFailure(:final error) => switch (error.code) {
    StorageErrorCode.tooLarge => 'Please choose a smaller picture.',
    StorageErrorCode.contentTypeNotAllowed => 'Please choose a JPEG or a PNG.',
    StorageErrorCode.cancelled => 'You have stopped it.',
    _ => 'That did not work. Please try again.',
  },
};
```

`pause`, `resume` and `cancel` tell whether they had an effect: a small file is often done before.
`uploadFile` takes the path of a file on the device, which a browser does not have.

An upload belongs to the app that is open. It does not go on after the app was ended, and it is not
queued while the device is offline, unlike a write to Firestore.

## Show a file

```dart
final url = await storage.getDownloadUrl(path);
```

Whoever has this URL can read the file, also without signing in and whatever your Security Rules
say. Keep the path in your documents, and not the URL: it can be revoked, and then it is dead.

`downloadBytes` loads the file itself and obeys the rules. It stops at 10 MB unless you give it
another `maxBytes`.

## List and delete

```dart
final page = await storage.getPage('users/$userId', limit: 20);
for (final entry in page.dataOrNull?.items ?? const <StorageEntry>[]) {
  print(entry.path);
}
await storage.hardDelete(path);
```

The result is the same kind of page as in Firestore: pass `next` as `after` for the following one.
`hardDelete` has its name because there is no trash. A bucket can keep deleted files for some days,
see [soft delete of Cloud Storage](https://cloud.google.com/storage/docs/soft-delete).
