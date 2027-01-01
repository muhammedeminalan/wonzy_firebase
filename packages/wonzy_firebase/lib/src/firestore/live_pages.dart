import 'dart:async';

import 'package:meta/meta.dart';
import 'package:wonzy_firebase/src/firestore/firestore_error.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

/// The pages of a live list that are loaded so far, as one list.
@immutable
final class LoadedPages<T> {
  /// Creates the list, for example to test a widget.
  const LoadedPages({
    required this.items,
    this.hasMore = false,
    this.isFromCache = false,
  });

  /// The items of every loaded page, in the order of the list. It cannot be
  /// changed, because every listener gets the same one.
  final List<T> items;

  /// Whether [LivePages.loadMore] can find more.
  ///
  /// The local cache does not know where the list ends. So this is `true`
  /// while [isFromCache] is, unless there are no items.
  final bool hasMore;

  /// Whether the items come from the local cache, and the server may have
  /// others.
  final bool isFromCache;
}

/// Listens to the first documents that match, as many as [size].
typedef OpenPages<T> =
    Stream<FirestoreResult<LoadedPages<T>>> Function(int size);

/// A list that hears about changes and grows page by page.
///
/// ```dart
/// final pages = fire.clubs.orderBy((c) => c.name.ascending()).watchPages();
/// pages.stream.listen(show);
/// await pages.loadMore(); // When the user has scrolled to the end.
/// ```
///
/// All loaded pages are one query with a growing limit, and have one listener
/// of the SDK. So a document that is added, deleted or moved anywhere, also
/// from one page to another, is in the right place once. While the next page
/// loads, there is a second listener.
///
/// The price is that every [loadMore] reads the earlier pages again: five pages
/// of 20 cost 20 + 40 + 60 + 80 + 100 = 300 reads. For a long list use bigger
/// pages, or `getPage`, which reads every document once and does not hear about
/// changes.
final class LivePages<T> {
  /// Lists what `open` returns, [pageSize] documents more with every page.
  @internal
  LivePages(this._open, {required int pageSize, required Duration timeout})
    : _pageSize = pageSize,
      _size = pageSize,
      _timeout = timeout;

  final OpenPages<T> _open;
  final int _pageSize;
  final Duration _timeout;

  /// How many documents [_loaded] listens to.
  int _size;
  StreamSubscription<void>? _loaded;
  FirestoreResult<LoadedPages<T>>? _last;
  final _listeners = <MultiStreamController<FirestoreResult<LoadedPages<T>>>>{};

  /// Listens to the longer list until it takes the place of [_loaded].
  StreamSubscription<void>? _next;
  Completer<FirestoreResult<LoadedPages<T>>>? _loading;
  Timer? _timer;

  /// The loaded pages, now and again after every change.
  ///
  /// Several listeners share one of the SDK. It starts with the first of them
  /// and stops with the last. Who comes back later gets the same number of
  /// pages, and pays for them again.
  ///
  /// A failure is an event. Call [loadMore] to try again.
  late final Stream<FirestoreResult<LoadedPages<T>>> stream = Stream.multi((
    listener,
  ) {
    _listeners.add(listener);
    listener.onCancel = () {
      _listeners.remove(listener);
      if (_listeners.isEmpty) _stop();
    };
    if (_last case final last?) listener.add(last);
    _loaded ??= _open(_size).listen(_tell);
  });

  /// Adds the next page to the list.
  ///
  /// Completes with the longer list, which [stream] has as well. Calls at the
  /// same time load one page. Without more documents it changes nothing. After
  /// a failure of [stream] it loads the same pages again. Before the first
  /// answer it waits for that, and then loads the next page.
  ///
  /// When it fails, the list stays as it is. Offline it fails with
  /// [FirestoreErrorCode.timeout], unless the local cache has the whole page.
  /// When the last listener goes away meanwhile, it fails with
  /// [FirestoreErrorCode.cancelled].
  ///
  /// Throws a [StateError] when nobody listens to [stream].
  Future<FirestoreResult<LoadedPages<T>>> loadMore() {
    if (_listeners.isEmpty) {
      throw StateError('Listen to the stream before you load more.');
    }
    if (_loading case final loading?) return loading.future;
    final loading = _loading = Completer();
    _timer = Timer(_timeout, () => _finish(const FireFailure(_late)));
    if (_last case final last?) _loadAfter(last, loading);
    return loading.future;
  }

  void _loadAfter(
    FirestoreResult<LoadedPages<T>> last,
    Completer<FirestoreResult<LoadedPages<T>>> loading,
  ) {
    final pages = last.dataOrNull;
    if (pages != null && !pages.hasMore) return _finish(last);
    final size = pages == null ? _size : _size + _pageSize;
    _next = _open(size).listen((result) {
      if (loading.isCompleted) return _tell(result);
      if (result case FireSuccess(:final data)) {
        // Only a part is in the cache. The rest comes from the server.
        if (data.isFromCache && data.items.length < size) return;
        unawaited(_loaded?.cancel());
        _loaded = _next;
        _next = null;
        _size = size;
        _tell(result);
      }
      _finish(result);
    });
  }

  static const _late = FirestoreError(
    FirestoreErrorCode.timeout,
    message: 'The server did not send the next page in time.',
  );

  static const _stopped = FirestoreError(
    FirestoreErrorCode.cancelled,
    message: 'Nobody listens to the list any more.',
  );

  void _tell(FirestoreResult<LoadedPages<T>> result) {
    final isFirst = _last == null;
    _last = result;
    for (final listener in _listeners) {
      listener.add(result);
    }
    final loading = _loading;
    if (!isFirst || loading == null) return;
    // Somebody wanted the next page before there was a first one.
    result.isSuccess ? _loadAfter(result, loading) : _finish(result);
  }

  /// Ends the loading of the next page, if there is one.
  void _finish(FirestoreResult<LoadedPages<T>> result) {
    _timer?.cancel();
    unawaited(_next?.cancel());
    _next = null;
    _loading?.complete(result);
    _loading = null;
  }

  void _stop() {
    _finish(const FireFailure(_stopped));
    unawaited(_loaded?.cancel());
    _loaded = null;
    _last = null;
  }
}
