import 'package:firebase_database/firebase_database.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';
import 'package:wonzy_firebase_database/src/database_error.dart';
import 'package:wonzy_firebase_database/src/database_keys.dart';
import 'package:wonzy_firebase_database/src/database_node.dart';

/// What a query sorts by. The server can only do one at a time.
enum QueryOrder {
  /// By the key of each child.
  key,

  /// By the value of each child.
  value,

  /// By a field of each child.
  child,
}

/// The order, the bounds and the limit of a query.
///
/// Two with the same content are equal, so a cursor knows its query.
@immutable
final class QueryShape {
  /// Creates a shape. Call [check] before it is used.
  const QueryShape({
    this.order = QueryOrder.key,
    this.child,
    this.startAt,
    this.startAfter,
    this.endAt,
    this.endBefore,
    this.equalTo,
    this.limitToFirst,
    this.limitToLast,
  });

  /// What the children are sorted by.
  final QueryOrder order;

  /// The path of the field, for [QueryOrder.child] only.
  final String? child;

  /// The bounds. `null` means that there is none.
  final Object? startAt;

  /// See [startAt].
  final Object? startAfter;

  /// See [startAt].
  final Object? endAt;

  /// See [startAt].
  final Object? endBefore;

  /// See [startAt].
  final Object? equalTo;

  /// The number of children from the start, or `null` for all.
  final int? limitToFirst;

  /// The number of children from the end, or `null` for all.
  final int? limitToLast;

  /// Throws a [DatabaseError] about [path] when the SDK would not take it.
  ///
  /// The SDKs stop the app, or return nothing, for most of these mistakes.
  void check(String path) {
    Never fail(String message) => throw DatabaseError(
      DatabaseErrorCode.invalidArgument,
      message: message,
      path: path,
    );

    if (child case final child? when !isDatabasePath('$path/$child')) {
      fail('"$child" is not the path of a child.');
    }
    final starts = [startAt, startAfter, equalTo].nonNulls;
    final ends = [endAt, endBefore, equalTo].nonNulls;
    if (starts.length > 1 || ends.length > 1) {
      fail('A query has one start and one end. equalTo is both.');
    }
    for (final bound in [...starts, ...ends]) {
      final isValid = switch (bound) {
        final String text => order != QueryOrder.key || isDatabaseKey(text),
        final num number => number.isFinite,
        _ => bound is bool,
      };
      // Without the bound, which can be data of a user.
      if (!isValid) {
        fail(
          order == QueryOrder.key
              ? 'A bound is not a key.'
              : 'A bound is a ${bound.runtimeType}, not a bool, a finite '
                    'number or a String.',
        );
      }
    }
    final limits = [limitToFirst, limitToLast].nonNulls;
    if (limits.length > 1 || limits.any((limit) => limit < 1)) {
      fail('A query has one limit, which is positive.');
    }
  }

  /// This query of the SDK, below [reference].
  Query from(DatabaseReference reference) {
    var query = ended(started(ordered(reference)));
    if (limitToFirst case final limit?) query = query.limitToFirst(limit);
    if (limitToLast case final limit?) query = query.limitToLast(limit);
    return query;
  }

  /// The order only. It comes first: on Apple platforms the plugin returns
  /// nothing for a bound that comes before the order.
  Query ordered(DatabaseReference reference) => switch (order) {
    QueryOrder.key => reference.orderByKey(),
    QueryOrder.value => reference.orderByValue(),
    QueryOrder.child => reference.orderByChild(child!),
  };

  /// [query] with the start of this shape.
  Query started(Query query) => switch (this) {
    QueryShape(startAt: final value?) => query.startAt(value),
    QueryShape(startAfter: final value?) => query.startAfter(value),
    QueryShape(equalTo: final value?) => query.startAt(value),
    _ => query,
  };

  /// [query] with the end of this shape.
  Query ended(Query query) => switch (this) {
    QueryShape(endAt: final value?) => query.endAt(value),
    QueryShape(endBefore: final value?) => query.endBefore(value),
    QueryShape(equalTo: final value?) => query.endAt(value),
    _ => query,
  };

  /// The same query for a caller that drops what [isExcluded], and what is more
  /// than the limit, as [trim] does.
  ///
  /// It asks for the key of `startAfter` and `endBefore` too. The SDKs look for
  /// the next possible key instead, and can miss some: after `9` they go on at
  /// `10`, without `09` (`FNextPushId.m`, `PushIdGenerator` and
  /// `NextPushId.ts`, where `a` is also followed by `a-`, without `a b`).
  QueryShape get inclusive => order != QueryOrder.key
      ? this
      : QueryShape(
          startAt: startAt ?? startAfter,
          endAt: endAt ?? endBefore,
          limitToFirst: _plusOne(limitToFirst, startAfter),
          limitToLast: _plusOne(limitToLast, endBefore),
        );

  static int? _plusOne(int? limit, Object? bound) =>
      limit == null || bound == null ? limit : limit + 1;

  /// Whether [node] is at `startAfter` or `endBefore`. The SDK of Windows knows
  /// neither, and returns it (`firebase_database_plugin.cpp`).
  bool isExcluded(DatabaseNode node) {
    final value = sortValueOf(node);
    return value != null && (value == startAfter || value == endBefore);
  }

  /// [nodes] of the [inclusive] query as this one has them.
  List<DatabaseNode> trim(List<DatabaseNode> nodes) {
    final inside = [
      for (final node in nodes)
        if (!isExcluded(node)) node,
    ];
    final tooMany = inside.length - (limitToLast ?? inside.length);
    return inside
        .skip(tooMany > 0 ? tooMany : 0)
        .take(limitToFirst ?? inside.length)
        .toList();
  }

  /// What [node] is sorted by. `null` for a missing field.
  Object? sortValueOf(DatabaseNode node) {
    if (order == QueryOrder.key) return node.key;
    Object? value = node.value;
    for (final key in child?.split('/') ?? const <String>[]) {
      value = switch (value) {
        final Map<String, Object?> fields => fields[key],
        final List<Object?> items => switch (int.tryParse(key)) {
          final index? when index >= 0 && index < items.length => items[index],
          _ => null,
        },
        _ => null,
      };
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is QueryShape && other._parts == _parts;

  @override
  int get hashCode => _parts.hashCode;

  Object get _parts => (
    (order, child, limitToFirst, limitToLast),
    (startAt, startAfter, endAt, endBefore, equalTo),
  );
}

/// Where the next page of a [QueryShape] starts: after the child [key].
final class DatabaseCursor extends PageCursor {
  /// Creates a cursor for the page after [key].
  const DatabaseCursor({
    required this.path,
    required this.shape,
    required this.isDescending,
    required this.value,
    required this.key,
    required this.seen,
  });

  /// The list of the page.
  final String path;

  /// The query of the page.
  final QueryShape shape;

  /// Whether the pages go from the end to the start.
  final bool isDescending;

  /// What the last child was sorted by.
  final Object? value;

  /// The key of the last child.
  final String key;

  /// How many children without a value are before the next page.
  final int seen;
}

/// Compares keys as the database does: whole numbers of 32 bits first, by
/// value, then the rest by UTF-16 code units.
///
/// The same as `nameCompare` of the web SDK 12.19.0.
int compareKeys(String a, String b) {
  final first = _intOf(a);
  final second = _intOf(b);
  if (first == null && second == null) return a.compareTo(b);
  if (first == null) return 1;
  if (second == null) return -1;
  // '01' comes after '1'.
  return first == second
      ? a.length.compareTo(b.length)
      : first.compareTo(second);
}

final _integer = RegExp(r'^-?0*\d{1,10}$');

int? _intOf(String key) {
  if (!_integer.hasMatch(key)) return null;
  final value = int.parse(key);
  return value >= -2147483648 && value <= 2147483647 ? value : null;
}
