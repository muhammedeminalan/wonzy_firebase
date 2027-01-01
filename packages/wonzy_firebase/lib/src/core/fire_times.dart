/// Which times the package writes into the documents of a collection.
///
/// The fields are `createdAt` and `updatedAt`, or what `MetaFields` calls them.
/// A time that the package does not write is a field like any other: the model
/// may have it and set it.
///
/// Choose something else than [both] when other code reads the same documents
/// and does not expect the fields, for example Security Rules with a list of
/// the keys.
enum FireTimes {
  /// When the document was created, and when it was changed last.
  both(hasCreated: true, hasUpdated: true),

  /// Only when it was created, for documents that never change.
  created(hasCreated: true, hasUpdated: false),

  /// Only when it was changed last, such as for a counter.
  updated(hasCreated: false, hasUpdated: true),

  /// No times.
  none(hasCreated: false, hasUpdated: false);

  const FireTimes({required this.hasCreated, required this.hasUpdated});

  /// Whether the time of the creation is written.
  final bool hasCreated;

  /// Whether the time of the last change is written.
  final bool hasUpdated;
}
