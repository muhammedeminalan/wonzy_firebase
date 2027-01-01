import 'package:firebase_storage/firebase_storage.dart' show ListOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/storage.dart';

import '../support/storage_stubs.dart';

/// A cursor of another product, such as Firestore.
final class _OtherCursor extends PageCursor {
  const _OtherCursor();
}

void main() {
  late StubStorage sdk;
  late WonzyStorage storage;
  late List<ListOptions?> requests;

  setUp(() {
    sdk = StubStorage();
    storage = WonzyStorage(sdk);
    requests = [];
  });

  /// Makes the SDK return [pages] of [folder], with their number as token.
  void answer(String folder, List<StubListResult> pages) =>
      sdk.at(folder).onList = (options) async {
        requests.add(options);
        return pages[int.parse(options?.pageToken ?? '0')];
      };

  test('shows the folders and then the files', () async {
    answer('users', [
      StubListResult(
        files: ['users/a.jpg', 'users/b.jpg'],
        folders: ['users/u1'],
      ),
    ]);

    final page = (await storage.getPage('users')).dataOrNull;

    expect(page?.items, const [
      StorageEntry('users/u1', isFolder: true),
      StorageEntry('users/a.jpg', isFolder: false),
      StorageEntry('users/b.jpg', isFolder: false),
    ]);
    expect(page?.next, isNull);
    expect(page?.hasMore, isFalse);
    expect(requests.single?.maxResults, 1000);
    expect(requests.single?.pageToken, isNull);
  });

  test('goes through all pages, also an empty one', () async {
    answer('users', [
      StubListResult(files: ['users/a'], nextPageToken: '1'),
      StubListResult(nextPageToken: '2'),
      StubListResult(files: ['users/b']),
    ]);

    final names = <String>[];
    PageCursor? next;
    for (var page = 1; page <= 3; page++) {
      final result = await storage.getPage('users', limit: 1, after: next);
      names.addAll([for (final entry in result.dataOrNull!.items) entry.name]);
      next = result.dataOrNull?.next;
      expect(next == null, page == 3, reason: 'page $page');
    }

    expect(names, ['a', 'b']);
    expect(
      [for (final request in requests) request?.pageToken],
      [null, '1', '2'],
    );
    expect([for (final request in requests) request?.maxResults], [1, 1, 1]);
  });

  for (final (path, folder) in [
    ('', ''),
    ('/', ''),
    ('users/', 'users'),
    ('/users/u1/', 'users/u1'),
  ]) {
    test('"$path" is the folder "$folder"', () async {
      answer(folder, [StubListResult(nextPageToken: '1'), StubListResult()]);

      final first = (await storage.getPage(path)).dataOrNull;
      final second = await storage.getPage(folder, after: first?.next);

      expect(second.isSuccess, isTrue);
      expect(sdk.references.keys, [folder]);
    });
  }

  group('is an invalid argument before the SDK is called:', () {
    Future<void> expectInvalid(
      Future<StorageResult<PageResult<StorageEntry>>> list,
    ) async {
      final result = await list;

      expect(result.errorOrNull?.code, StorageErrorCode.invalidArgument);
      expect(requests, isEmpty);
    }

    test('a cursor of another product', () async {
      answer('users', [StubListResult()]);

      await expectInvalid(
        storage.getPage('users', after: const _OtherCursor()),
      );
    });

    test('a cursor of another folder', () async {
      answer('users', [StubListResult(nextPageToken: '0')]);
      answer('clubs', [StubListResult()]);
      final next = (await storage.getPage('users')).dataOrNull?.next;
      requests.clear();

      await expectInvalid(storage.getPage('clubs', after: next));
    });

    test('a cursor of the same folder in another bucket', () async {
      answer('users', [StubListResult(nextPageToken: '0')]);
      final next = (await storage.getPage('users')).dataOrNull?.next;
      requests.clear();
      sdk = StubStorage(bucket: 'other');
      storage = WonzyStorage(sdk);
      answer('users', [StubListResult()]);

      await expectInvalid(storage.getPage('users', after: next));
    });

    test('a limit that the SDK does not take', () async {
      answer('users', [StubListResult()]);

      for (final limit in [-1, 0, 1001]) {
        await expectInvalid(storage.getPage('users', limit: limit));
      }
      for (final limit in [1, 1000]) {
        expect(
          (await storage.getPage('users', limit: limit)).isSuccess,
          isTrue,
        );
        requests.clear();
      }
    });

    test('a path with an empty part', () async {
      for (final path in ['//', 'a//b', 'gs://other/a']) {
        await expectInvalid(storage.getPage(path));
      }
      expect(sdk.references, isEmpty);
    });
  });

  test('returns the error of the SDK', () async {
    final exception = storageException('unauthorized');
    sdk.at('users').onList = (_) async => throw exception;

    final error = (await storage.getPage('users')).errorOrNull;

    expect(error?.code, StorageErrorCode.permissionDenied);
    expect(error?.cause, same(exception));
  });

  test('entries are equal when path and kind are', () {
    // Not const: equal constants are the same object.
    // ignore_for_file: prefer_const_constructors
    final entry = StorageEntry('users/a.jpg', isFolder: false);

    expect(entry, StorageEntry('users/a.jpg', isFolder: false));
    expect(
      entry.hashCode,
      StorageEntry('users/a.jpg', isFolder: false).hashCode,
    );
    expect(entry, isNot(StorageEntry('users/a.jpg', isFolder: true)));
    expect(entry, isNot(StorageEntry('users/b.jpg', isFolder: false)));
    expect(entry.name, 'a.jpg');
    expect('$entry', 'StorageEntry(users/a.jpg)');
    expect('${StorageEntry('users', isFolder: true)}', 'StorageEntry(users/)');
  });
}
