// The classes of the SDK are sealed, so that it can add members. Here every
// member that is missing throws an UnimplementedError.
// ignore_for_file: subtype_of_sealed_class

part of 'fake_firestore.dart';

@immutable
final class _FakeMetadata implements SnapshotMetadata {
  const _FakeMetadata({
    required this.isFromCache,
    required this.hasPendingWrites,
  });

  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;

  @override
  bool operator ==(Object other) =>
      other is _FakeMetadata &&
      other.isFromCache == isFromCache &&
      other.hasPendingWrites == hasPendingWrites;

  @override
  int get hashCode => Object.hash(isFromCache, hasPendingWrites);

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}

/// One document. Without [_fields] it does not exist.
final class _FakeSnapshot implements DocumentSnapshot<Json> {
  _FakeSnapshot(
    this._db,
    this._path,
    this._fields, {
    bool isFromCache = false,
    bool hasPendingWrites = false,
    ServerTimestampBehavior times = ServerTimestampBehavior.none,
  }) : _times = times,
       metadata = _FakeMetadata(
         isFromCache: isFromCache,
         hasPendingWrites: hasPendingWrites,
       );

  final FakeFirestore _db;
  final String _path;
  final Json? _fields;

  /// What [data] returns for a server time that is not set yet.
  final ServerTimestampBehavior _times;

  @override
  final _FakeMetadata metadata;

  @override
  String get id => _path.split('/').last;

  @override
  DocumentReference<Json> get reference => _db.doc(_path);

  @override
  bool get exists => _fields != null;

  @override
  Json? data() => switch (_fields) {
    null => null,
    final fields => snapshotFields(fields, _times),
  };

  bool _hasSameFields(_FakeSnapshot other) => isSame(other._fields, _fields);

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}

final class _FakeQueryDocument extends _FakeSnapshot
    implements QueryDocumentSnapshot<Json> {
  _FakeQueryDocument(
    FakeFirestore db,
    FoundDoc doc, {
    required super.isFromCache,
    required super.times,
  }) : super(db, doc.path, doc.fields, hasPendingWrites: doc.isPending);

  @override
  Json data() => super.data()!;
}

final class _FakeQuerySnapshot implements QuerySnapshot<Json> {
  _FakeQuerySnapshot(this.docs, {required bool isFromCache})
    : metadata = _FakeMetadata(
        isFromCache: isFromCache,
        hasPendingWrites: docs.any((doc) => doc.metadata.hasPendingWrites),
      );

  @override
  final List<_FakeQueryDocument> docs;

  @override
  final _FakeMetadata metadata;

  /// What the same listener got before.
  _FakeQuerySnapshot? _before;

  @override
  int get size => docs.length;

  /// As in the SDK, every change has the index that it has after those before
  /// it, and changes of the metadata do not count.
  @override
  late final List<DocumentChange<Json>> docChanges = () {
    final old = [...?_before?.docs];
    final paths = {for (final doc in docs) doc._path};
    final changes = <DocumentChange<Json>>[];
    for (final doc in [...old]) {
      if (paths.contains(doc._path)) continue;
      final index = old.indexOf(doc);
      old.removeAt(index);
      changes.add(_FakeChange(DocumentChangeType.removed, doc, index, -1));
    }
    for (final (index, doc) in docs.indexed) {
      final oldIndex = old.indexWhere((other) => other._path == doc._path);
      final type = oldIndex < 0
          ? DocumentChangeType.added
          : DocumentChangeType.modified;
      if (oldIndex >= 0 && old.removeAt(oldIndex)._hasSameFields(doc)) {
        old.insert(index, doc);
        continue;
      }
      old.insert(index, doc);
      changes.add(_FakeChange(type, doc, oldIndex, index));
    }
    return changes;
  }();

  bool _hasOtherMetadata(_FakeQuerySnapshot other) =>
      metadata != other.metadata ||
      docs.indexed.any((doc) => doc.$2.metadata != other.docs[doc.$1].metadata);

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}

final class _FakeChange implements DocumentChange<Json> {
  _FakeChange(this.type, this.doc, this.oldIndex, this.newIndex);

  @override
  final DocumentChangeType type;

  @override
  final _FakeQueryDocument doc;

  @override
  final int oldIndex;

  @override
  final int newIndex;
}
