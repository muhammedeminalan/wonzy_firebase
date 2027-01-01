// Hand-written doubles of the SDK. `fake_cloud_firestore` cannot hang, answer
// from the cache or show which options it was called with.
//
// The SDK marks its classes as sealed with an annotation. A double has to
// implement them.
// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/deleted_filter.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart' show docFrom;
import 'package:wonzy_firebase/src/firestore/firestore_reader.dart';

typedef Json = Map<String, Object?>;

/// An error of the SDK.
FirebaseException sdkError(String code, [String? message]) =>
    FirebaseException(plugin: 'cloud_firestore', code: code, message: message);

/// A collection that returns the same [document] for every id, and is read as
/// [query] is.
final class StubCollection implements CollectionReference<Json> {
  StubCollection(this.document, {this.query});

  final StubDocument document;
  final StubQuery? query;
  final ids = <String?>[];

  @override
  Query<Json> limit(int limit) => query!.limit(limit);

  @override
  Future<QuerySnapshot<Json>> get([GetOptions? options]) => query!.get(options);

  @override
  String get path => 'clubs';

  @override
  DocumentReference<Json> doc([String? path]) {
    ids.add(path);
    return document;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A collection that writes down how it is queried, and returns [docs].
final class RecordingCollection implements CollectionReference<Json> {
  RecordingCollection(this.calls, this.docs, {this.onAggregate, this.error});

  final List<String> calls;
  final List<StubSnapshot> docs;

  /// What [count] and [aggregate] answer.
  final Future<AggregateQuerySnapshot> Function()? onAggregate;

  /// Every read fails with it.
  final Object? error;

  @override
  String get path => 'clubs';

  @override
  Query<Json> where(
    Object fieldOrFilter, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    if (fieldOrFilter is Filter) calls.add('filter');
    return this;
  }

  @override
  Query<Json> orderBy(Object field, {bool descending = false}) {
    calls.add('$field ${descending ? 'down' : 'up'}');
    return this;
  }

  @override
  Query<Json> limit(int limit) {
    calls.add('limit $limit');
    return this;
  }

  @override
  Query<Json> limitToLast(int limit) {
    calls.add('last $limit');
    return this;
  }

  @override
  Query<Json> startAt(Iterable<Object?> values) => _bound('startAt', values);

  @override
  Query<Json> startAfter(Iterable<Object?> values) =>
      _bound('startAfter', values);

  @override
  Query<Json> endAt(Iterable<Object?> values) => _bound('endAt', values);

  @override
  Query<Json> endBefore(Iterable<Object?> values) =>
      _bound('endBefore', values);

  Query<Json> _bound(String name, Iterable<Object?> values) {
    calls.add('$name ${values.join(', ')}');
    return this;
  }

  @override
  AggregateQuery count() => StubAggregateQuery(onAggregate!);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #aggregate) {
      final field = invocation.positionalArguments.first;
      calls.add(switch (field) {
        sum(:final field) => 'sum $field',
        average(:final field) => 'average $field',
        _ => '$field',
      });
      return StubAggregateQuery(onAggregate!);
    }
    return super.noSuchMethod(invocation);
  }

  @override
  Query<Json> startAfterDocument(DocumentSnapshot<Object?> document) {
    calls.add('after ${document.id}');
    return this;
  }

  @override
  Future<QuerySnapshot<Json>> get([GetOptions? options]) async =>
      error == null ? StubQuerySnapshot(docs) : Future.error(error!);
}

/// An aggregate that does what the test says.
final class StubAggregateQuery implements AggregateQuery {
  StubAggregateQuery(this.onGet);

  final Future<AggregateQuerySnapshot> Function() onGet;

  @override
  Future<AggregateQuerySnapshot> get({
    AggregateSource source = AggregateSource.server,
  }) => onGet();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The answer to an aggregate.
final class StubAggregate implements AggregateQuerySnapshot {
  StubAggregate({this.count, this.value});

  @override
  final int? count;

  final double? value;

  @override
  double? getSum(String field) => value;

  @override
  double? getAverage(String field) => value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A document whose calls do what the test says.
final class StubDocument implements DocumentReference<Json> {
  StubDocument({this.onGet, this.onWrite, this.events});

  /// What listeners hear. The argument `includeMetadataChanges` is required,
  /// as in the SDK it decides whether an empty answer is ever confirmed.
  final Stream<DocumentSnapshot<Json>>? events;

  @override
  Stream<DocumentSnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => includeMetadataChanges ? events! : throw UnimplementedError();

  final Future<DocumentSnapshot<Json>> Function(GetOptions options)? onGet;
  final Future<void> Function(Map<Object, Object?> data)? onWrite;

  @override
  String get path => 'clubs/a';

  @override
  String get id => 'a';

  @override
  Future<DocumentSnapshot<Json>> get([GetOptions? options]) =>
      onGet!(options ?? const GetOptions());

  @override
  Future<void> set(Json data, [SetOptions? options]) => onWrite!(data);

  @override
  Future<void> update(Map<Object, Object?> data) => onWrite!(data);

  @override
  Future<void> delete() => onWrite!(const {});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A query whose calls do what the test says.
final class StubQuery implements Query<Json> {
  StubQuery({this.onGet, this.events});

  /// See [StubDocument.events].
  final Stream<QuerySnapshot<Json>>? events;

  @override
  Stream<QuerySnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => includeMetadataChanges ? events! : throw UnimplementedError();

  final Future<QuerySnapshot<Json>> Function(GetOptions options)? onGet;

  /// What the query was narrowed to, in order.
  final calls = <String>[];

  @override
  Query<Json> limit(int limit) {
    calls.add('limit $limit');
    return this;
  }

  @override
  Query<Json> startAfterDocument(DocumentSnapshot<Object?> document) {
    calls.add('after ${document.id}');
    return this;
  }

  @override
  Future<QuerySnapshot<Json>> get([GetOptions? options]) =>
      onGet!(options ?? const GetOptions());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What a read of one document returns. Without [fields] it does not exist.
final class StubDocumentSnapshot implements DocumentSnapshot<Json> {
  StubDocumentSnapshot(
    this.fields, {
    this.id = 'a',
    DocumentReference<Json>? reference,
    bool isFromCache = false,
    bool hasPendingWrites = false,
  }) : reference = reference ?? _Reference('clubs/$id'),
       metadata = StubMetadata(
         isFromCache: isFromCache,
         hasPendingWrites: hasPendingWrites,
       );

  final Json? fields;

  @override
  final String id;

  @override
  final DocumentReference<Json> reference;

  @override
  final SnapshotMetadata metadata;

  @override
  bool get exists => fields != null;

  @override
  Json? data() => fields;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A document in the answer of a query. It always exists.
final class StubSnapshot extends StubDocumentSnapshot
    implements QueryDocumentSnapshot<Json> {
  StubSnapshot(
    Json super.fields, {
    super.id,
    super.reference,
    super.isFromCache,
    super.hasPendingWrites,
  });

  @override
  Json data() => fields!;
}

/// What a query returns.
final class StubQuerySnapshot implements QuerySnapshot<Json> {
  /// Every document counts as changed, unless [changed] says something else.
  StubQuerySnapshot(this.docs, {bool isFromCache = false, int? changed})
    : metadata = StubMetadata(isFromCache: isFromCache),
      docChanges = List.filled(changed ?? docs.length, _Change());

  @override
  final List<StubSnapshot> docs;

  @override
  final List<DocumentChange<Json>> docChanges;

  @override
  final SnapshotMetadata metadata;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class StubMetadata implements SnapshotMetadata {
  StubMetadata({this.isFromCache = false, this.hasPendingWrites = false});

  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;
}

final class _Change implements DocumentChange<Json> {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Reference implements DocumentReference<Json> {
  _Reference(this.path);

  @override
  final String path;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A database whose calls do what the test says.
final class StubFirestore implements FirebaseFirestore {
  StubFirestore({this.onCommit, this.onTransaction, this.onCollection});

  /// Without it, collections are those of an empty fake.
  final CollectionReference<Json> Function()? onCollection;

  final Future<void> Function()? onCommit;

  /// Gets the body that the code under test gave to the SDK.
  final Future<Object?> Function(
    Future<Object?> Function(Transaction transaction) body,
    Duration timeout,
  )?
  onTransaction;

  /// What the code under test asked for last.
  int? maxAttempts;

  final batches = <StubBatch>[];
  final _collections = FakeFirebaseFirestore();

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) =>
      onCollection?.call() ?? _collections.collection(collectionPath);

  @override
  WriteBatch batch() {
    final batch = StubBatch(onCommit);
    batches.add(batch);
    return batch;
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    this.maxAttempts = maxAttempts;
    return await onTransaction!(transactionHandler, timeout) as T;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Counts what would be sent.
final class StubBatch implements WriteBatch {
  StubBatch(this._onCommit);

  final Future<void> Function()? _onCommit;
  int writes = 0;
  int commits = 0;

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) =>
      writes++;

  @override
  void update<T>(DocumentReference<T> document, T data) => writes++;

  @override
  void delete(DocumentReference<Object?> document) => writes++;

  @override
  Future<void> commit() {
    commits++;
    return _onCommit?.call() ?? Future.value();
  }
}

/// A transaction that reads [documents] by path and records its writes.
final class StubTransaction implements Transaction {
  /// Every read fails with [error] when there is one.
  StubTransaction([this.documents = const {}, this.error]);

  final Map<String, StubDocumentSnapshot> documents;
  final Exception? error;
  final writes = <(String, Object?)>[];

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    if (error case final error?) throw error;
    final document = documents[documentReference.path];
    return (document ?? StubDocumentSnapshot(null)) as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) {
    writes.add((documentReference.path, data));
    return this;
  }

  @override
  Transaction update(
    DocumentReference<Object?> documentReference,
    Map<Object, Object?> data,
  ) {
    writes.add((documentReference.path, data));
    return this;
  }

  @override
  Transaction delete(DocumentReference<Object?> documentReference) {
    writes.add((documentReference.path, null));
    return this;
  }
}

/// Reads a document as a collection does.
extension ReadModel on FirestoreReader {
  Future<FirestoreResult<T?>> getDocument<T extends Object>(
    CollectionReference<Json> collection,
    String id,
    FromDoc<T> fromDoc, {
    DeletedFilter? filter,
    ReadPolicy policy = ReadPolicy.serverFirst,
  }) async {
    final result = await getSnapshot(collection, id, policy: policy);
    return result.flatMap<T?>(
      (snapshot) => parseDocument(docFrom(snapshot), fromDoc, filter: filter),
    );
  }
}
