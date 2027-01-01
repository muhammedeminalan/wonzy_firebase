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

The policy refuses a file before anything is sent, which saves the user time. Somebody who does
not use your app does not meet it: only Security Rules protect the bucket, so have the same limits
there. Without a `StorageConfig`, every file is uploaded.

`storage.dart` is an import of its own, so an app without it has less code. The plugin
`firebase_storage` is still a dependency of every app that uses this package.

- [Upload](#upload)
- [A file of the device](#a-file-of-the-device)
- [Pause, resume, cancel](#pause-resume-cancel)
- [Show a file](#show-a-file)
- [What the server knows](#what-the-server-knows)
- [List and delete](#list-and-delete)
- [How long it tries](#how-long-it-tries)
- [What the codes mean](#what-the-codes-mean)

A path is the whole path in the bucket, such as `users/u1/avatar.jpg`. An empty one, `.`, `..`,
one that ends with `/`, and one with `//` or a line break fail with `invalidArgument`. A `..`
inside of a longer path is not refused, so do not build a path from what a user typed.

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

The upload starts at once and returns a `StorageUpload`. Its `result` is a `StorageResult`, short
for `FireResult<T, StorageError>`, with the path of the file for a document of yours. A file that
is there already is replaced, unless the Security Rules forbid it.

An upload belongs to the app that is open. Without a connection it waits, [up to 10
minutes](#how-long-it-tries). Unlike a write to Firestore, it is not kept for the next start of
the app.

## A file of the device

`uploadFile` takes the path of a file, and does not load it into memory. A browser has no such
paths, so it fails there with `unsupportedPlatform`:

```dart
final video = storage.uploadFile(
  'users/$userId/video.mp4',
  localPath: localPath,
  contentType: 'video/mp4',
  cacheControl: 'private, max-age=3600',
  customMetadata: {'clubId': clubId},
);
```

Both calls take `cacheControl`, the header that a download gets, and `customMetadata`, texts that
are stored with the file. Without a file at `localPath` the result is `unreadableFile`.

## Pause, resume, cancel

```dart
if (await video.pause()) print('Paused.');
if (await video.resume()) print('It goes on.');
if (await video.cancel()) print('Stopped for good.');
```

`false` means that the upload has ended, as a small file often has, or that the SDK refused. Only
`cancel` tells for sure whether it had an effect: for the other two, look at `state`. `state` is
what the upload does now, and `states` is a stream that starts with it and ends with the upload.
To show more than a percentage, `switch` over the state:

```dart
String textOf(StorageUploadState state) => switch (state) {
  StorageUploadRunning(:final bytesTransferred, :final totalBytes) =>
    '$bytesTransferred of $totalBytes bytes',
  StorageUploadPaused() => 'Paused',
  StorageUploadSucceeded(:final path) => 'Saved as $path',
  StorageUploadCancelled() => 'Stopped',
  StorageUploadFailed(:final error) => 'Failed: ${error.code.name}',
};
```

Every `StorageUploadState` has `bytesTransferred`, `totalBytes`, `fraction` from 0 to 1, and
`isFinal`, which is `true` for the last three.

## Show a file

```dart
final url = await storage.getDownloadUrl(path);
```

Whoever has this URL can read the file, also without signing in and whatever your Security Rules
say. Keep the path in your documents, and not the URL: it can be revoked, and then it is dead.

```dart
final picture = await storage.downloadBytes(path, maxBytes: 2 * 1024 * 1024);
if (picture case FireSuccess(:final data)) print('${data.length} bytes');
```

`downloadBytes` loads the file itself and obeys the rules. It fails with `tooLarge` above 10 MiB,
which is 10,485,760 bytes, unless you give it another `maxBytes`. On the web, the bucket needs a
[CORS
configuration](https://firebase.google.com/docs/storage/web/download-files#cors_configuration).

## What the server knows

```dart
final info = await storage.getFileInfo(path);
if (info case FireSuccess(:final data)) {
  print('${data.contentType}, ${data.sizeBytes} bytes, ${data.updatedAt}');
  print(data.customMetadata['clubId']);
}
```

A `StorageFileInfo` has the `path`, `sizeBytes`, `contentType`, `cacheControl`, `customMetadata`,
and the times `createdAt` and `updatedAt` in UTC. The type is what the app said at the upload:
nobody has looked into the file.

## List and delete

```dart
final page = await storage.getPage('users/$userId', limit: 20);
for (final entry in page.dataOrNull?.items ?? const <StorageEntry>[]) {
  print(entry.path);
}
await storage.hardDelete(path);
```

The result is the same kind of page as in Firestore: a `PageResult`. Pass `next` as `after` for
the following one. Only a `next` that is `null` is the end: a page can be short or empty and still
have a next one. `limit` is 1000 by default, which is also the most. A `StorageEntry` has the
`path`, its last part as `name`, and `isFolder`. A list has the files and folders right below the
path. A folder that does not exist is an empty one, and the empty path is the root of the bucket.
Your Security Rules need `rules_version = '2'` and have to allow `list`. Lists do not work on
Windows.

`hardDelete` has its name because there is no trash. A bucket can keep deleted files for some
days, see [soft delete of Cloud Storage](https://cloud.google.com/storage/docs/soft-delete).

## How long it tries

The SDK tries by itself: about 10 minutes for an upload and a download, and 2 minutes for
everything else. Then the call fails with `unavailable`. To wait less, tell the SDK before the
first call:

```dart
storage.nativeStorage
  ..setMaxUploadRetryTime(const Duration(minutes: 1))
  ..setMaxDownloadRetryTime(const Duration(minutes: 1))
  ..setMaxOperationRetryTime(const Duration(seconds: 10));
```

Not every platform does: Windows fails at once with `unknown` and ignores these settings. iPhones
and Macs do not try again when only the server cannot be found. On the web, `downloadBytes` is not
repeated when the connection breaks, and says `unknown`.

`nativeStorage` is the `FirebaseStorage` of the SDK, also for everything that is not covered here.
Its calls throw a `FirebaseException`.

## What the codes mean

| Code | Means |
|---|---|
| `permissionDenied`, `unauthenticated` | The Security Rules or App Check said no. Rules that read `resource` answer this for a missing file too. `unauthenticated` is also nobody signed in, or a session that has ended |
| `notFound` | There is no file at this path |
| `unavailable` | The server cannot be reached. Windows says `unknown`, and so does a download on the web that breaks off |
| `cancelled` | Somebody called `cancel`, or the system stopped the upload |
| `tooLarge`, `contentTypeNotAllowed` | The policy or `maxBytes` refused the file |
| `unreadableFile` | There is no file at `localPath` |
| `invalidArgument` | The path cannot be right, a cursor belongs to another folder, `limit` is not from 1 to 1000, or `maxBytes` is not above 0 |
| `bucketNotFound` | The project has no bucket, or not the one in the configuration |
| `quotaExceeded` | The quota of the bucket is used up |
| `corrupted` | The server did not get what was sent. Upload the file again |
| `unsupportedPlatform` | The platform cannot do this |
| `unknown` | Anything else. Look at `message`, and at `cause` when it comes from Firebase |

A `StorageError` has the `code`, and for your logs `message`, `cause` and `stackTrace`.
`isUnexpected` is `true` for what looks like a bug or a wrong setup: `invalidArgument`,
`bucketNotFound`, `quotaExceeded`, `corrupted`, `unsupportedPlatform` and `unknown`. Storage has
no `onUnexpectedError`, so send those to your crash reporting where you handle the failure.
