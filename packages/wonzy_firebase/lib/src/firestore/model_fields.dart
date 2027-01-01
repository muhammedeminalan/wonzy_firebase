part of 'wonzy_fire.dart';

/// A field that holds a list or a set of [E].
///
/// The generator creates it. [V] is the type of the field in the model, such as
/// `List<String>` or `Set<int>?`.
final class ListFieldRef<E, V extends Iterable<E>?> extends FieldRef<V> {
  /// Creates a reference. [encodeItem] converts one item, as `encode` of
  /// [FieldRef.new] does for a whole value. It is not called for `null`.
  ListFieldRef(
    super.segments, {
    Object? Function(E item)? encodeItem,
    super.rules,
  }) : _encodeItem = encodeItem,
       super(
         // A set becomes a list, which is what Firestore stores.
         encode: (items) => items
             ?.map(
               (item) =>
                   item == null || encodeItem == null ? item : encodeItem(item),
             )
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
  ///
  /// The rules of a model in [items] are checked. How long the list becomes is
  /// not known, so its `@MaxLength` is not.
  FieldChange arrayUnion(Iterable<E> items) {
    final stored = items.map(_storedItem).toList();
    return FieldChange._(
      this,
      FieldValue.arrayUnion(stored),
      _rules?.problemOfItems(stored, '$this'),
    );
  }

  /// Removes the [items] from the list, every time they occur.
  FieldChange arrayRemove(Iterable<E> items) => FieldChange._(
    this,
    FieldValue.arrayRemove(items.map(_storedItem).toList()),
  );
}

/// Changes of a field that holds an [int].
///
/// The result is not known, so `@Min` and `@Max` are not checked.
extension IntFieldChanges on FieldRef<int?> {
  /// Adds [by] to the number. A missing field and `null` count as 0.
  ///
  /// The server adds, so no change of somebody else is lost.
  FieldChange increment(int by) =>
      FieldChange._(this, FieldValue.increment(by));
}

/// Changes of a field that holds a [double] or a [num].
///
/// The result is not known, so `@Min` and `@Max` are not checked.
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
  ///
  /// For a field in a map that is `null` or missing, see [MapFieldRef].
  FieldChange serverTimestamp() =>
      FieldChange._(this, FieldValue.serverTimestamp());
}

/// A field that holds a map with fields of its own, as a model of type [V].
///
/// The generator writes a subclass with a getter for each of them.
///
/// A change of one of them, when the map is `null` or missing, creates a map
/// with only this field. The document cannot be read afterwards if the model
/// needs more, and fails with [FirestoreErrorCode.parse]. Set the whole map
/// instead:
///
/// ```dart
/// (c) => [c.address.city.set('Ankara')] // c.address must exist.
/// (c) => [c.address.set(const Address(city: 'Ankara'))]
/// ```
///
/// A whole map cannot have the time of the server. Set the map first, and
/// then the time in another update.
@reopen
abstract base class MapFieldRef<V> extends FieldRef<V> {
  /// Lets generated code extend this class.
  const MapFieldRef(super.segments, {super.encode, super.rules});

  /// The path of the field [name] in this map.
  @protected
  List<String> pathOf(String name) => [...?_segments, name];
}
