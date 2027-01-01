import 'package:meta/meta.dart';

/// Where the next page of a list starts.
///
/// Opaque: take it from [PageResult.next] and give it to the same call that
/// returned the page.
@immutable
abstract base class PageCursor {
  /// Lets a product of this package, or a fake in a test, define its cursor.
  const PageCursor();
}

/// A part of a longer list.
@immutable
final class PageResult<T> {
  /// Creates a page, for example to return it from a fake in a test.
  const PageResult({required this.items, this.next});

  /// The items of this page, in the order of the list.
  final List<T> items;

  /// Where the next page starts, or `null` when this is the last one.
  final PageCursor? next;

  /// Whether there is another page.
  bool get hasMore => next != null;
}
