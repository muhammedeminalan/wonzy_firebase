import 'package:test/test.dart';
import 'package:wonzy_firebase_core/wonzy_firebase_core.dart';

final class _Cursor extends PageCursor {
  const _Cursor();
}

void main() {
  test('a page with a cursor has more', () {
    expect(const PageResult(items: [1], next: _Cursor()).hasMore, isTrue);
    expect(const PageResult(items: [1]).hasMore, isFalse);
  });

  test('a page comes from the server unless it says otherwise', () {
    expect(const PageResult(items: [1]).isFromCache, isFalse);
  });
}
