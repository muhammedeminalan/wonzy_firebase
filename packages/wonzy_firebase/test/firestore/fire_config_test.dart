import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/firestore.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart'
    show checkFireConfig;

void main() {
  test('the defaults are valid', () {
    expect(() => checkFireConfig(const FireConfig()), returnsNormally);
  });

  for (final (name, config) in [
    ('readTimeout', const FireConfig(readTimeout: Duration.zero)),
    ('readTimeout', const FireConfig(readTimeout: Duration(seconds: -1))),
    ('writeTimeout', const FireConfig(writeTimeout: Duration.zero)),
    ('writeTimeout', const FireConfig(writeTimeout: Duration(seconds: -1))),
    ('pageSize', const FireConfig(pageSize: 0)),
    ('pageSize', const FireConfig(pageSize: -1)),
    ('retry.maxAttempts', const FireConfig(retry: RetryPolicy(maxAttempts: 0))),
    (
      'retry.maxAttempts',
      const FireConfig(retry: RetryPolicy(maxAttempts: -1)),
    ),
  ]) {
    test('$name must be positive', () {
      expect(
        () => checkFireConfig(config),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', name)),
      );
    });
  }
}
