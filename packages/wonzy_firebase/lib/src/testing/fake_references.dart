// The classes of the SDK are sealed, so that it can add members. Here every
// member that is missing throws an UnimplementedError.
// ignore_for_file: subtype_of_sealed_class

part of 'fake_firestore.dart';

final class _FakeCollection extends _FakeQuery
    implements CollectionReference<Json> {
  _FakeCollection(FakeFirestore db, String path) : super(db, QueryParts(path));

  @override
  String get path => _parts.path;

  @override
  String get id => path.split('/').last;

  @override
  DocumentReference<Json>? get parent => switch (path.lastIndexOf('/')) {
    -1 => null,
    final end => firestore.doc(path.substring(0, end)),
  };

  /// A new id is not random, so that a failing test fails again. Ids of 20
  /// letters and digits look like those of the SDK.
  @override
  DocumentReference<Json> doc([String? path]) => firestore.doc(
    '${this.path}/'
    '${path ?? 'fake${'${++firestore._idCount}'.padLeft(16, '0')}'}',
  );

  @override
  Future<DocumentReference<Json>> add(Json data) async {
    final document = doc();
    await document.set(data);
    return document;
  }
}

@immutable
final class _FakeDocument implements DocumentReference<Json> {
  const _FakeDocument(this.firestore, this.path);

  @override
  final FakeFirestore firestore;

  @override
  final String path;

  @override
  String get id => path.split('/').last;

  @override
  CollectionReference<Json> get parent =>
      firestore.collection(path.substring(0, path.lastIndexOf('/')));

  @override
  CollectionReference<Json> collection(String collectionPath) =>
      firestore.collection('$path/$collectionPath');

  Future<void> _ask() => firestore._ask(FakeRequest(FakeRequestKind.get, path));

  _FakeSnapshot _read({
    required bool isFromCache,
    ServerTimestampBehavior times = ServerTimestampBehavior.none,
  }) {
    if (!isFromCache) firestore._known.add(path);
    final doc = firestore
        ._view(isFromCache: isFromCache)
        .where((doc) => doc.path == path)
        .firstOrNull;
    return _FakeSnapshot(
      firestore,
      path,
      doc?.fields,
      isFromCache: isFromCache,
      hasPendingWrites: doc?.isPending ?? false,
      times: times,
    );
  }

  @override
  Future<DocumentSnapshot<Json>> get([GetOptions? options]) => firestore._get(
    _ask,
    options,
    ({required isFromCache, times = ServerTimestampBehavior.none}) {
      if (isFromCache && !firestore._isKnown(path)) {
        throw _exception(FirestoreErrorCode.unavailable, path);
      }
      return _read(isFromCache: isFromCache, times: times);
    },
  );

  @override
  Stream<DocumentSnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => firestore._listen<DocumentSnapshot<Json>, _FakeSnapshot>(
    _ask,
    _read,
    isNews: (before, after) =>
        !after._hasSameFields(before) ||
        includeMetadataChanges && after.metadata != before.metadata,
    isKnown: (snapshot) => snapshot.exists,
  );

  @override
  Future<void> set(Json data, [SetOptions? options]) async =>
      firestore._write([_set(this, data, options)]);

  @override
  Future<void> update(Map<Object, Object?> data) async =>
      firestore._write([_update(this, data)]);

  @override
  Future<void> delete() async => firestore._write([_delete(this)]);

  @override
  bool operator ==(Object other) =>
      other is DocumentReference &&
      identical(other.firestore, firestore) &&
      other.path == path;

  @override
  int get hashCode => Object.hash(firestore, path);

  @override
  String toString() => 'DocumentReference($path)';

  @override
  dynamic noSuchMethod(Invocation invocation) => _unsupported(invocation);
}
