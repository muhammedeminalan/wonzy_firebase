import 'dart:io';

import 'package:path/path.dart' as p;

/// Replaces the content of [file] with [bytes], completely or not at all.
///
/// The new content is a file of its own until it is complete, so a full disk
/// cannot cut [file] off. A link stays a link, and the permissions stay too.
///
/// Throws a [FileSystemException] when it is not possible.
void replaceFile(File file, List<int> bytes) {
  final target = File(file.resolveSymbolicLinksSync());
  // To move a file needs no right to write the one that it replaces.
  target.openSync(mode: FileMode.append).closeSync();
  final name = p.basename(target.path);
  // In the same directory, because a move to another disk would be a copy.
  final temporary = target.parent.createTempSync('.$name.');
  try {
    final copy = target.copySync(p.join(temporary.path, name));
    _keepMode(from: target, to: copy);
    copy
      ..writeAsBytesSync(bytes, flush: true)
      ..renameSync(target.path);
  } finally {
    temporary.deleteSync(recursive: true);
  }
}

/// On Linux a copy loses the permissions that the umask forbids.
void _keepMode({required File from, required File to}) {
  final mode = _modeOf(from);
  if (_modeOf(to) == mode) return;
  Process.runSync('chmod', [mode.toRadixString(8), to.path]);
  if (_modeOf(to) != mode) {
    throw FileSystemException('The permissions cannot be kept', from.path);
  }
}

int _modeOf(File file) => file.statSync().mode & 0xfff;
