/// Whether two values of a document are equal, also inside lists and maps.
bool sameValue(Object? a, Object? b) => switch ((a, b)) {
  (final Map<Object?, Object?> a, final Map<Object?, Object?> b) =>
    a.length == b.length &&
        a.entries.every(
          (entry) =>
              b.containsKey(entry.key) && sameValue(entry.value, b[entry.key]),
        ),
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        a.indexed.every((item) => sameValue(item.$2, b[item.$1])),
  // NaN is not equal to itself, but it is the same value.
  (final double a, final double b) when a.isNaN => b.isNaN,
  _ => a == b,
};
