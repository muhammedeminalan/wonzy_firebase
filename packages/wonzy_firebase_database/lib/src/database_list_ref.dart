part of 'wonzy_database.dart';

/// A list of children that are models of type [T].
///
/// ```dart
/// final messages = DatabaseListRef<Message>(
///   db,
///   path: 'rooms/{roomId}/messages',
///   keys: {'roomId': roomId},
///   fromNode: (node) => Message.fromJson(node.fields),
///   toValue: (message) => message.toJson(),
/// );
/// ```
///
/// It is a query too: all children by their key. For [push] this is the order
/// in which the devices made the keys, see [newKey].
final class DatabaseListRef<T extends Object> extends DatabaseQuery<T> {
  /// Creates a list at [path].
  ///
  /// Names in braces are replaced by [keys]. A key from a link can then never
  /// lead to another place.
  ///
  /// [fromNode] makes a model of a child. Whatever it throws becomes a failure
  /// with the path of the child. [toValue] returns what is stored: a `bool`, a
  /// `num`, a `String`, or a list or map of them. `ServerValue.timestamp` of
  /// the SDK stands for the time of the server.
  ///
  /// Throws an [ArgumentError] when [path] is not a path, or when one of the
  /// [keys] is missing or cannot be a key.
  DatabaseListRef(
    WonzyDatabase db, {
    required String path,
    required T Function(DatabaseNode node) fromNode,
    required Object? Function(T value) toValue,
    Map<String, String> keys = const {},
  }) : this._(db, fillPath(path, keys), fromNode, toValue);

  DatabaseListRef._(
    WonzyDatabase db,
    String path,
    T Function(DatabaseNode node) fromNode,
    this._toValue,
  ) : super._(db, path, fromNode, const QueryShape());

  final Object? Function(T value) _toValue;

  /// The list of the SDK, for everything that this package does not cover.
  DatabaseReference get nativeReference => _reference;

  /// The child with this [key].
  ///
  /// Throws an [ArgumentError] when it cannot be a key. Ask [isDatabaseKey]
  /// first when it comes from outside of the app, for example from a link. A
  /// key that is too long is a failure of every call of the child.
  DatabaseValueRef<T> child(String key) {
    if (!isDatabaseKey(key)) {
      throw ArgumentError.value(key, 'key', 'not a key of the database');
    }
    return DatabaseValueRef._(_db, '$path/$key', _fromNode, _toValue);
  }

  /// A new key. Costs nothing and works offline.
  ///
  /// It starts with the time at which this device made it, as far as the device
  /// knows the time of the server. So it comes after the keys that were made
  /// before, but not always after those that are in the database: a child that
  /// waited in the queue of another device is stored late, and sorted by its
  /// early key. To see children in the order in which they arrive, store
  /// `ServerValue.timestamp` and sort by it.
  ///
  /// For a child that is written together with something else, see
  /// [WonzyDatabase.update].
  String newKey() => nativeReference.push().key!;

  /// Adds [value] with a new key.
  ///
  /// Offline it is queued, and the key is valid already. Do not call it again
  /// for a queued one: that adds a second child.
  @useResult
  Future<DatabaseResult<PushReceipt>> push(T value) async {
    final key = newKey();
    final result = await child(key).set(value);
    return result.map(
      (receipt) => PushReceipt(
        key: key,
        isConfirmed: receipt.isConfirmed,
        settled: receipt.settled,
      ),
    );
  }

  /// The children sorted by the field [child], which can be a path such as
  /// `address/city`.
  ///
  /// The order is fixed: first the children without the field, then `false`,
  /// `true`, numbers, texts and last of all maps. Children with the same value
  /// are sorted by their key. Texts are compared by their code units, so `Z`
  /// comes before `a`.
  ///
  /// A bound of one type leaves the others out only on its side: with
  /// `startAt: 5` the texts are still in. The children without the field come
  /// with `endBefore: false`.
  ///
  /// Needs `".indexOn": "field"` in the Rules of the list. Without it
  /// [getList] and [getPage] fail, and [watchList] downloads the whole list.
  ///
  /// The SDK of Windows also counts the children at [startAfter] and
  /// [endBefore] for a limit. They are left out here, so there can be fewer
  /// than the limit, also on a page. [PageResult.next] is right all the same.
  DatabaseQuery<T> orderByChild(
    String child, {
    Object? startAt,
    Object? startAfter,
    Object? endAt,
    Object? endBefore,
    Object? equalTo,
    int? limitToFirst,
    int? limitToLast,
  }) => _ordered(
    QueryShape(
      order: QueryOrder.child,
      child: child,
      startAt: startAt,
      startAfter: startAfter,
      endAt: endAt,
      endBefore: endBefore,
      equalTo: equalTo,
      limitToFirst: limitToFirst,
      limitToLast: limitToLast,
    ),
  );

  /// The children sorted by their key. Needs no index.
  ///
  /// Keys that are whole numbers of 32 bits come first, by their value. The
  /// others are compared by their code units.
  ///
  /// [startAfter] and [endBefore] cost one child more, because the SDKs cannot
  /// leave it out without losing others: after `9` they skip `09`, and on the
  /// web after `a` also `a b`. Only [nativeQuery] is as the SDK does it.
  DatabaseQuery<T> orderByKey({
    String? startAt,
    String? startAfter,
    String? endAt,
    String? endBefore,
    int? limitToFirst,
    int? limitToLast,
  }) => _ordered(
    QueryShape(
      startAt: startAt,
      startAfter: startAfter,
      endAt: endAt,
      endBefore: endBefore,
      limitToFirst: limitToFirst,
      limitToLast: limitToLast,
    ),
  );

  /// The children sorted by their own value, for a list of numbers or texts
  /// such as `scores/{userId}: 12`.
  ///
  /// The order and the bounds are the ones of [orderByChild]. Needs
  /// `".indexOn": ".value"` in the Rules of the list.
  DatabaseQuery<T> orderByValue({
    Object? startAt,
    Object? startAfter,
    Object? endAt,
    Object? endBefore,
    Object? equalTo,
    int? limitToFirst,
    int? limitToLast,
  }) => _ordered(
    QueryShape(
      order: QueryOrder.value,
      startAt: startAt,
      startAfter: startAfter,
      endAt: endAt,
      endBefore: endBefore,
      equalTo: equalTo,
      limitToFirst: limitToFirst,
      limitToLast: limitToLast,
    ),
  );

  DatabaseQuery<T> _ordered(QueryShape shape) =>
      DatabaseQuery._(_db, path, _fromNode, shape);
}
