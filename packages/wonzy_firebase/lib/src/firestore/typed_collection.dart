part of 'wonzy_fire.dart';

/// A collection of documents that are models of type [T].
///
/// The generator creates it for a model. To write it by hand, use
/// [CollectionRef].
base class TypedCollection<T extends Object, F extends TypedFields>
    extends FireQuery<T, F> {
  /// Creates a collection at [path], such as `clubs`.
  ///
  /// The path of a collection below a document names the ids, and [ids] has
  /// their values. An id from a link can then never lead to another collection:
  ///
  /// ```dart
  /// path: 'clubs/{clubId}/posts',
  /// ids: {'clubId': clubId},
  /// ```
  ///
  /// With a [cache], [get] keeps documents in memory. The [times] say which
  /// times the package writes by itself.
  ///
  /// Throws an [ArgumentError] when [path] is not the path of a collection, or
  /// when one of the [ids] is missing or cannot be an id.
  TypedCollection(
    WonzyFire fire, {
    required String path,
    required F fields,
    required T Function(FireDoc doc) fromDoc,
    required Map<String, Object?> Function(T value) toMap,
    Map<String, String> ids = const {},
    FireCache? cache,
    FireTimes times = FireTimes.both,
  }) : this._(
         fire,
         fire.nativeFirestore.collection(_withIds(path, ids)),
         fields,
         fromDoc,
         toMap,
         cache,
         null,
         times,
       );

  TypedCollection._withSoftDelete(
    WonzyFire fire, {
    required String path,
    required F fields,
    required T Function(FireDoc doc) fromDoc,
    required Map<String, Object?> Function(T value) toMap,
    Map<String, String> ids = const {},
    FireCache? cache,
    FireTimes times = FireTimes.both,
  }) : this._(
         fire,
         fire.nativeFirestore.collection(_withIds(path, ids)),
         fields,
         fromDoc,
         toMap,
         cache,
         DeletedFilter(
           fire.config.metaFields.isDeleted,
           DeletedDocuments.exclude,
         ),
         times,
       );

  TypedCollection._(
    WonzyFire fire,
    this.nativeReference,
    F fields,
    T Function(FireDoc doc) fromDoc,
    this._toMap,
    this._cache,
    this._live,
    FireTimes times,
  ) : super._(
        _Source(fire, nativeReference.path, _live),
        fields,
        fromDoc,
        WritePayloads(fire._meta, softDelete: _live != null, times: times),
      ) {
    _cache?._check();
  }

  static String _withIds(String path, Map<String, String> ids) {
    final unused = {...ids.keys};
    final segments = [
      for (final segment in path.split('/'))
        if (segment.startsWith('{') && segment.endsWith('}'))
          _idFor(segment.substring(1, segment.length - 1), ids, unused)
        else
          segment,
    ];
    // The names of collections and of documents follow the same rules.
    if (segments.length.isEven || !segments.every(isValidDocumentId)) {
      throw ArgumentError.value(path, 'path', 'not the path of a collection');
    }
    if (unused.isNotEmpty) {
      throw ArgumentError.value(ids, 'ids', 'not in "$path": $unused');
    }
    return segments.join('/');
  }

  static String _idFor(
    String name,
    Map<String, String> ids,
    Set<String> unused,
  ) {
    unused.remove(name);
    final id = ids[name];
    if (id == null || !isValidDocumentId(id)) {
      throw ArgumentError.value(id, name, 'not the id of a document');
    }
    return id;
  }

  /// The collection of the SDK, for everything that this package does not
  /// cover.
  ///
  /// Writes that go directly to it do not add meta fields, and its queries
  /// include soft deleted documents.
  final CollectionReference<Map<String, Object?>> nativeReference;

  final Map<String, Object?> Function(T value) _toMap;
  final FireCache? _cache;

  /// Hides soft deleted documents. `null` without soft delete.
  final DeletedFilter? _live;

  /// Reads the document [id]. `null` when it does not exist.
  ///
  /// Offline it returns what the local cache of the SDK has. A document that is
  /// not there fails with [FirestoreErrorCode.unavailable], or with
  /// [FirestoreErrorCode.timeout] when the connection is slow: that it is
  /// missing is not known.
  ///
  /// Costs one read. With a [FireCache] a document in memory costs nothing.
  ///
  /// [policy] can say something else about the server and the cache. Calls for
  /// one document at the same time share one read, except with
  /// [ReadPolicy.serverOnly].
  @useResult
  Future<FirestoreResult<T?>> get(
    String id, {
    ReadPolicy policy = ReadPolicy.serverFirst,
  }) => _get(id, policy, _live);

  Future<FirestoreResult<T?>> _get(
    String id,
    ReadPolicy policy,
    DeletedFilter? filter,
  ) async {
    final snapshot = await _getSnapshot(id, policy);
    return snapshot.flatMap<T?>(
      (snapshot) => _fire._reader.parseDocument(
        docFrom(snapshot),
        _fromDoc,
        filter: filter,
      ),
    );
  }

  Future<FirestoreResult<DocumentSnapshot<Json>>> _getSnapshot(
    String id,
    ReadPolicy policy,
  ) async {
    Future<FirestoreResult<DocumentSnapshot<Json>>> read(ReadPolicy policy) =>
        _fire._reader.getSnapshot(nativeReference, id, policy: policy);

    if (_cache == null) return read(policy);
    final memory = _fire._cacheFor(nativeReference.path, _cache);
    switch (policy) {
      case ReadPolicy.cacheFirst || ReadPolicy.cacheOnly:
        if (memory.peek(id) case final kept?) return FireSuccess(kept);
        // The cache of the SDK may be older than the memory allows.
        return read(policy);
      case ReadPolicy.serverFirst || ReadPolicy.serverOnly:
        return memory.load(id, () async {
          final result = await read(policy);
          final metadata = result.dataOrNull?.metadata;
          return (
            result: result,
            // Only what the server said. A local write can still be rejected.
            storable:
                metadata != null &&
                !metadata.isFromCache &&
                !metadata.hasPendingWrites,
          );
        }, forceRefresh: policy == ReadPolicy.serverOnly);
    }
  }

  /// Returns the document [id] now, and again after every change. `null` when
  /// it does not exist.
  ///
  /// A failure is an event. After one of the server, such as
  /// [FirestoreErrorCode.permissionDenied], no other event follows: listen
  /// again to try again. When the local cache does not have the document and
  /// the server does not answer within two seconds, the event is
  /// [FirestoreErrorCode.unavailable], and the answer follows when it comes.
  ///
  /// A write of this device arrives at once. It can arrive a second time, when
  /// the server has set its times.
  ///
  /// Costs a read at the start and for each change, for every listener, unless
  /// the SDK already listens to the same document.
  @useResult
  Stream<FirestoreResult<T?>> watch(String id) => _watch(id, _live);

  Stream<FirestoreResult<T?>> _watch(String id, DeletedFilter? filter) => _fire
      ._watcher
      .watchDocument(nativeReference, id, _fromDoc, filter: filter);

  /// An id for a document that does not exist yet.
  ///
  /// The device makes it up, so this works offline and costs nothing. Use it
  /// when something else needs the id before the document is written, such as
  /// the path of a file, and pass it to [set].
  String newId() => nativeReference.doc().id;

  /// Creates a document with a new id, which is in [AddReceipt.id].
  ///
  /// The id is valid while the write is queued too.
  @useResult
  Future<FirestoreResult<AddReceipt>> add(T value) => _send(
    () => _toMap(value),
    (fields) => _fire._writer.add(nativeReference, _payloads, fields),
  );

  /// Creates the document [id] or replaces it completely.
  ///
  /// The times of creation and change start again, and a soft delete is undone.
  /// To change an existing document, use [update].
  @useResult
  Future<FirestoreResult<WriteReceipt>> set(String id, T value) => _send(
    () => _toMap(value),
    (fields) => _fire._writer.set(nativeReference, id, _payloads, fields),
  );

  /// Changes some fields of the document [id].
  ///
  /// ```dart
  /// await fire.clubs.update(id, (c) => [c.name.set('Chess')]);
  /// ```
  ///
  /// Fails with [FirestoreErrorCode.notFound] when the document does not exist.
  /// Offline that is known later, through [WriteReceipt.settled].
  ///
  /// Without a change, with two changes of one field, or with a change of a
  /// field that is written automatically, it fails with
  /// [FirestoreErrorCode.invalidArgument] and sends nothing.
  ///
  /// A change inside of a map that is `null` or missing creates an incomplete
  /// map, see [MapFieldRef].
  @useResult
  Future<FirestoreResult<WriteReceipt>> update(
    String id,
    List<FieldChange> Function(F fields) changes,
  ) => _send(
    () => FieldChange._toUpdate(changes(_fields)),
    (update) => _fire._writer.update(nativeReference, id, _payloads, update),
  );

  Map<Object, Object?> _optional(
    List<FieldChange> Function(F fields)? changes,
  ) => changes == null ? const {} : FieldChange._toUpdate(changes(_fields));

  /// Deletes the document [id] for good. This cannot be undone.
  ///
  /// A document that does not exist is a success. Documents in collections
  /// below it stay.
  @useResult
  Future<FirestoreResult<WriteReceipt>> hardDelete(String id) =>
      _fire._writer.hardDelete(nativeReference, id);

  /// The same writes, as a part of [batch].
  ///
  /// Throws a [StateError] when the batch belongs to another [WonzyFire].
  CollectionWrites<T, F> inBatch(FireBatch batch) =>
      CollectionWrites._(this, batch._scopeFor(_fire));

  /// Reads and writes of this collection, as a part of [transaction].
  ///
  /// Throws a [StateError] when the transaction belongs to another
  /// [WonzyFire].
  TransactionCollection<T, F> inTransaction(FireTransaction transaction) =>
      TransactionCollection._(this, transaction._scopeFor(_fire));

  /// The documents of every collection that has the same name as this one,
  /// wherever it is.
  ///
  /// ```dart
  /// // The posts of all clubs. Only the name "posts" counts, not the id.
  /// fire.posts(clubId: 'any')
  ///     .collectionGroup()
  ///     .where((p) => p.authorId.isEqualTo(userId))
  /// ```
  ///
  /// It needs two things that other queries do not need:
  ///
  /// - An index with the scope "collection group" for every filter and every
  ///   order, also for a single field. With soft delete there always is a
  ///   filter. Without the index it fails with
  ///   [FirestoreErrorCode.failedPrecondition].
  /// - Security Rules for the name at any depth, in version 2:
  ///   `match /{path=**}/posts/{postId}`. Without them it fails with
  ///   [FirestoreErrorCode.permissionDenied].
  ///
  /// The id of a parent is only in [FireDoc.path], so store it in a field when
  /// the model needs it. A filter on the id of the document takes its whole
  /// path.
  @useResult
  FireQuery<T, F> collectionGroup() => FireQuery._(
    _Source(_fire, nativeReference.id, _live, isGroup: true),
    _fields,
    _fromDoc,
    _payloads,
  );

  /// Runs [build], which calls code of the app, and turns what it throws into a
  /// failure.
  @useResult
  Future<FirestoreResult<R>> _send<I, R>(
    I Function() build,
    Future<FirestoreResult<R>> Function(I input) send,
  ) async {
    final I input;
    try {
      input = build();
    } on Object catch (error, stackTrace) {
      return _fire._guard.failure(error, stackTrace);
    }
    return send(input);
  }
}

/// A [TypedCollection] whose documents can be deleted and brought back.
///
/// Every read and query leaves out soft deleted documents, unless it says
/// something else. A document without the meta field, which this package did
/// not create, can be read by its id, but no query finds it.
base class TypedSoftDeleteCollection<T extends Object, F extends TypedFields>
    extends TypedCollection<T, F>
    with _LiveDocuments<T, F>
    implements SoftDeleteQuery<T, F> {
  /// Creates a collection. See [TypedCollection.new].
  TypedSoftDeleteCollection(
    super.fire, {
    required super.path,
    required super.fields,
    required super.fromDoc,
    required super.toMap,
    super.ids,
    super.cache,
    super.times,
  }) : super._withSoftDelete();

  /// Reads the document [id]. `null` when it does not exist, or is soft deleted
  /// and [includeDeleted] is `false`.
  ///
  /// See [TypedCollection.get].
  @override
  @useResult
  Future<FirestoreResult<T?>> get(
    String id, {
    ReadPolicy policy = ReadPolicy.serverFirst,
    bool includeDeleted = false,
  }) => _get(id, policy, includeDeleted ? null : _live);

  /// Returns the document [id] now, and again after every change. `null` when
  /// it does not exist, or is soft deleted and [includeDeleted] is `false`.
  ///
  /// See [TypedCollection.watch].
  @override
  @useResult
  Stream<FirestoreResult<T?>> watch(String id, {bool includeDeleted = false}) =>
      _watch(id, includeDeleted ? null : _live);

  @override
  @useResult
  SoftDeleteQuery<T, F> collectionGroup() =>
      SoftDeleteQuery._(super.collectionGroup());

  /// Every document, also the soft deleted ones.
  @useResult
  FireQuery<T, F> includeDeleted() => _query(DeletedDocuments.include);

  /// Only the soft deleted documents, for example for a trash can.
  @useResult
  DeletedQuery<T, F> onlyDeleted() =>
      DeletedQuery._(_query(DeletedDocuments.only));

  FireQuery<T, F> _query(DeletedDocuments documents) => FireQuery._(
    _Source(_fire, _source.path, DeletedFilter(_live!.field, documents)),
    _fields,
    _fromDoc,
    _payloads,
  );

  /// Hides the document [id] from reads and queries. [restore] brings it back.
  ///
  /// [actorId] is the user who deletes it. An empty one fails with
  /// [FirestoreErrorCode.invalidArgument].
  ///
  /// Fails with [FirestoreErrorCode.notFound] when the document does not exist.
  /// Offline that is known later, through [WriteReceipt.settled]. Deleting
  /// twice is a success and replaces the time and the user.
  ///
  /// The [changes] are part of the same write, such as a reason. They work and
  /// fail as those of [update], but there may be none.
  @useResult
  Future<FirestoreResult<WriteReceipt>> softDelete(
    String id, {
    required String actorId,
    List<FieldChange> Function(F fields)? changes,
  }) => _send(
    () => _optional(changes),
    (update) => _fire._writer.softDelete(
      nativeReference,
      id,
      _payloads,
      actorId: actorId,
      changes: update,
    ),
  );

  /// Undoes [softDelete] for the document [id].
  ///
  /// Fails with [FirestoreErrorCode.notFound] when the document does not exist.
  /// For a document that is not soft deleted it is a success.
  ///
  /// The [changes] are part of the same write, see [softDelete].
  @useResult
  Future<FirestoreResult<WriteReceipt>> restore(
    String id, {
    List<FieldChange> Function(F fields)? changes,
  }) => _send(
    () => _optional(changes),
    (update) =>
        _fire._writer.restore(nativeReference, id, _payloads, changes: update),
  );

  @override
  SoftDeleteWrites<T, F> inBatch(FireBatch batch) =>
      _SoftDeleteBatchCollection(this, batch._scopeFor(_fire));

  @override
  SoftDeleteTransactionCollection<T, F> inTransaction(
    FireTransaction transaction,
  ) => SoftDeleteTransactionCollection._(this, transaction._scopeFor(_fire));
}

/// A collection for a model without generated code.
///
/// ```dart
/// final clubs = CollectionRef<Club>(
///   fire,
///   path: 'clubs',
///   fromDoc: (doc) => Club.fromJson(doc.data, id: doc.id),
///   toMap: (club) => club.toJson(),
/// );
/// final query = clubs.where((f) => f['city'].isEqualTo('Izmir'));
/// final result = await query.getList();
/// ```
final class CollectionRef<T extends Object>
    extends TypedCollection<T, DocFields> {
  /// Creates a collection. See [TypedCollection.new].
  CollectionRef(
    super.fire, {
    required super.path,
    required super.fromDoc,
    required super.toMap,
    super.ids,
    super.cache,
    super.times,
  }) : super(fields: const DocFields());
}

/// A [CollectionRef] with soft delete.
final class SoftDeleteCollectionRef<T extends Object>
    extends TypedSoftDeleteCollection<T, DocFields> {
  /// Creates a collection. See [TypedCollection.new].
  SoftDeleteCollectionRef(
    super.fire, {
    required super.path,
    required super.fromDoc,
    required super.toMap,
    super.ids,
    super.cache,
    super.times,
  }) : super(fields: const DocFields());
}
