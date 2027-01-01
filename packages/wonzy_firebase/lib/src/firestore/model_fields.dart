part of 'wonzy_fire.dart';

/// A field that holds a list or a set of [E].
///
/// The generator creates it. [V] is the type of the field in the model, such as
/// `List<String>` or `Set<int>?`.
base class ListFieldRef<E, V extends Iterable<E>?> extends FieldRef<V> {
  /// Creates a reference. [encodeItem] converts one item, as `encode` of
  /// [FieldRef.new] does for a whole value. It is not called for `null`.
  ListFieldRef(super.segments, {Object? Function(E item)? encodeItem})
    : _encodeItem = encodeItem,
      super(
        encode: encodeItem == null
            ? null
            : (items) => items
                  ?.map((item) => item == null ? null : encodeItem(item))
                  .toList(),
      );

  final Object? Function(E item)? _encodeItem;

  Object? _storedItem(E item) {
    final encode = _encodeItem;
    return item == null || encode == null ? item : encode(item);
  }

  /// The list contains [item], which cannot be `null`.
  FireFilter contains(E item) =>
      _condition(_Operator.contains, _storedItem(item));

  /// The list contains at least one of 1 to 30 [items].
  FireFilter containsAny(Iterable<E> items) =>
      _condition(_Operator.containsAny, items.map(_storedItem).toList());
}

/// Changes of a field that holds a list or a set.
extension ListFieldChanges<E> on ListFieldRef<E, Iterable<E>?> {
  /// Adds the [items] that the list does not contain yet.
  ///
  /// The server adds them, so no change of somebody else is lost.
  FieldChange arrayUnion(Iterable<E> items) => FieldChange._(
    this,
    FieldValue.arrayUnion(items.map(_storedItem).toList()),
  );

  /// Removes the [items] from the list, every time they occur.
  FieldChange arrayRemove(Iterable<E> items) => FieldChange._(
    this,
    FieldValue.arrayRemove(items.map(_storedItem).toList()),
  );
}

/// Changes of a field that holds an [int].
extension IntFieldChanges on FieldRef<int?> {
  /// Adds [by] to the number. A missing field and `null` count as 0.
  ///
  /// The server adds, so no change of somebody else is lost.
  FieldChange increment(int by) =>
      FieldChange._(this, FieldValue.increment(by));
}

/// Changes of a field that holds a [double] or a [num].
extension NumberFieldChanges on FieldRef<num?> {
  /// Adds [by] to the number. A missing field and `null` count as 0.
  ///
  /// The server adds, so no change of somebody else is lost.
  FieldChange increment(num by) =>
      FieldChange._(this, FieldValue.increment(by));
}

/// Changes of a field that holds a [DateTime].
extension TimeFieldChanges on FieldRef<DateTime?> {
  /// Sets the time at which the server applies the change.
  FieldChange serverTimestamp() =>
      FieldChange._(this, FieldValue.serverTimestamp());
}

/// A field that holds a map with fields of its own, as a model of type [V].
///
/// The generator writes a subclass with a getter for each of them.
abstract base class MapFieldRef<V> extends FieldRef<V> {
  /// Lets generated code extend this class.
  const MapFieldRef(super.segments, {super.encode});

  /// The path of the field [name] in this map.
  @protected
  List<String> pathOf(String name) => [...?_segments, name];
}
