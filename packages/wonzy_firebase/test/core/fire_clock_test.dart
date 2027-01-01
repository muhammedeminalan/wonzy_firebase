import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/core/fire_clock.dart';

void main() {
  test('the system clock tells the current moment in UTC', () {
    final before = DateTime.now();
    final now = systemClock();
    final after = DateTime.now();

    expect(now.isUtc, isTrue);
    expect(now.isBefore(before), isFalse);
    expect(now.isAfter(after), isFalse);
  });
}
