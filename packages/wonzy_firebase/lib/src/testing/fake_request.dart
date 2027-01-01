import 'package:meta/meta.dart';

/// What a [FakeRequest] wants, as Security Rules name it.
enum FakeRequestKind {
  /// To read one document.
  get,

  /// To read, listen to, count or add up the documents of a query.
  list,

  /// To write a document that does not exist yet.
  create,

  /// To change a document that exists, also when `set` replaces it.
  update,

  /// To remove a document. A soft delete is an [update].
  delete,
}

/// A call that reaches the server of a `FakeFirestore`.
@immutable
final class FakeRequest {
  /// Creates a request, for example to test the function that answers it.
  const FakeRequest(this.kind, this.path, {this.data});

  /// What it wants.
  final FakeRequestKind kind;

  /// The path of the document. For a [FakeRequestKind.list] the path of the
  /// collection, or the name of a collection group.
  final String path;

  /// The whole document as it would be after a create or an update. Every time
  /// is a [DateTime] in UTC. `null` for everything else.
  final Map<String, Object?>? data;

  @override
  String toString() => 'FakeRequest(${kind.name}, $path)';
}
