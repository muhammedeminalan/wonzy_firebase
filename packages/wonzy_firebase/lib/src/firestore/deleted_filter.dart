import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';

/// Which documents of a collection with soft delete a read returns.
enum DeletedDocuments {
  /// Only documents that are not soft deleted.
  exclude,

  /// Every document.
  include,

  /// Only documents that are soft deleted.
  only,
}

/// Applies [DeletedDocuments] to queries and to single documents.
@immutable
final class DeletedFilter {
  /// Creates the filter on the meta [field].
  const DeletedFilter(this.field, this.documents);

  /// The name of the meta field `isDeleted`.
  final String field;

  /// Which documents pass.
  final DeletedDocuments documents;

  /// Adds the condition to [query].
  Query<Json> apply(Query<Json> query) => switch (documents) {
    DeletedDocuments.exclude => query.where(field, isEqualTo: false),
    DeletedDocuments.include => query,
    DeletedDocuments.only => query.where(field, isEqualTo: true),
  };

  /// Whether the document with these [fields] passes.
  ///
  /// Without the meta field it counts as not deleted here. A query cannot do
  /// the same: Firestore never returns documents that lack a filtered field.
  bool allows(Json fields) => switch (documents) {
    DeletedDocuments.exclude => fields[field] != true,
    DeletedDocuments.include => true,
    DeletedDocuments.only => fields[field] == true,
  };

  @override
  bool operator ==(Object other) =>
      other is DeletedFilter &&
      other.field == field &&
      other.documents == documents;

  @override
  int get hashCode => Object.hash(field, documents);
}
