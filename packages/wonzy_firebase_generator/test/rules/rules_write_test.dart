import 'dart:io';
import 'dart:typed_data';

import 'package:test/fake.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/rules/rules_command.dart';

import '../support/rules_app.dart';

const _empty = '// wonzy:begin clubs\n// wonzy:end clubs\n';

/// A disk that gets full while a file with rules is written.
final class _FullDisk extends IOOverrides {
  @override
  File createFile(String path) {
    final file = super.createFile(path);
    return path.endsWith('.rules') ? _FullDiskFile(file) : file;
  }
}

final class _FullDiskFile extends Fake implements File {
  _FullDiskFile(this._file);

  final File _file;

  @override
  String get path => _file.path;

  @override
  Directory get parent => _file.parent;

  @override
  Uint8List readAsBytesSync() => _file.readAsBytesSync();

  @override
  String resolveSymbolicLinksSync() => _file.resolveSymbolicLinksSync();

  @override
  RandomAccessFile openSync({FileMode mode = FileMode.read}) =>
      _file.openSync(mode: mode);

  @override
  File copySync(String newPath) => _file.copySync(newPath);

  @override
  FileStat statSync() => _file.statSync();

  @override
  void writeAsBytesSync(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) {
    _file.writeAsBytesSync(bytes.sublist(0, 10));
    throw FileSystemException(
      'writeFrom failed',
      path,
      const OSError('No space left on device', 28),
    );
  }
}

List<String> _namesIn(Directory directory) =>
    [for (final entity in directory.listSync()) entity.uri.pathSegments.last]
      ..sort();

void main() {
  test('a full disk changes nothing and leaves nothing behind', () async {
    final app = await createWith(_empty);
    final before = _namesIn(app);

    final run = await IOOverrides.runWithIOOverrides(
      () => runIn(app),
      _FullDisk(),
    );
    expect(run, (
      exit: RulesExit.failed,
      out: '',
      err: 'Cannot write firestore.rules: No space left on device.\n',
    ));
    expect(rulesOf(app).readAsStringSync(), _empty);
    expect(_namesIn(app), before);
  });

  test('a link stays a link, and its file is changed', () async {
    final app = await createWith(_empty);
    final firebase = Directory('${app.path}/firebase')..createSync();
    final file = rulesOf(app).renameSync('${firebase.path}/prod.rules');
    final link = Link(rulesOf(app).path)..createSync('firebase/prod.rules');

    expect((await runIn(app)).exit, RulesExit.upToDate);
    expect(link.targetSync(), 'firebase/prod.rules');
    expect(file.readAsStringSync(), clubsBlock);
    expect(_namesIn(firebase), ['prod.rules']);
  }, testOn: '!windows');

  // A umask usually forbids the second one.
  for (final mode in const ['640', '666']) {
    test('the permissions $mode stay', () async {
      final app = await createWith(_empty);
      Process.runSync('chmod', [mode, rulesOf(app).path]);

      expect((await runIn(app)).exit, RulesExit.upToDate);
      expect(rulesOf(app).readAsStringSync(), clubsBlock);
      expect((rulesOf(app).statSync().mode & 0xfff).toRadixString(8), mode);
    }, testOn: '!windows');
  }
}
