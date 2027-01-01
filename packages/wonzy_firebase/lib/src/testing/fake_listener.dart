part of 'fake_firestore.dart';

typedef _Read<S> =
    S Function({required bool isFromCache, ServerTimestampBehavior times});

/// A stream that is open.
final class _Listener<S extends Object> {
  _Listener(
    this._db,
    this._controller,
    this._ask,
    this._read,
    this._isNews,
    this._isKnown,
  );

  final FakeFirestore _db;
  final StreamController<Object> _controller;
  final Future<void> Function() _ask;
  final _Read<S> _read;
  final bool Function(S before, S after) _isNews;
  final bool Function(S snapshot) _isKnown;

  S? _last;

  /// Counts the connections, because the answer to an old one must not count.
  int _connection = 0;
  bool _hasServerAnswer = false;

  void reset() {
    _last = null;
    _connection++;
    _hasServerAnswer = false;
  }

  void disconnect() {
    _connection++;
    _hasServerAnswer = false;
    update();
  }

  /// Tells what the cache knows, and then what the server has.
  Future<void> connect() async {
    update();
    if (!_db._isOnline) return;
    final connection = ++_connection;
    try {
      await _ask();
    } on Object catch (error, stackTrace) {
      if (connection != _connection) return;
      _db._listeners.remove(this);
      _controller.addError(error, stackTrace);
      return;
    }
    if (connection != _connection) return;
    _hasServerAnswer = true;
    update();
  }

  /// Tells the listener when there is something new.
  void update() {
    final snapshot = _read(isFromCache: !_hasServerAnswer);
    final isNew = switch (_last) {
      final last? => _isNews(last, snapshot),
      // Online, the answer of the server will follow.
      null => _hasServerAnswer || !_db._isOnline || _isKnown(snapshot),
    };
    if (!isNew) return;
    _last = snapshot;
    _controller.add(snapshot);
  }
}
