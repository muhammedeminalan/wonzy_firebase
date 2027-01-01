import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/functions/json_values.dart';

/// As dart2js writes it: the value comes first.
class _WebTypeError extends TypeError {
  @override
  String toString() =>
      'TypeError: "ada@example.com": type \'String\' is not a subtype of type '
      "'int'";
}

void main() {
  test('describeError names the types, but not the value', () {
    expect(
      describeError(_WebTypeError()),
      "a TypeError: type 'String' is not a subtype of type 'int'",
    );
    expect(describeError(StateError('ada@example.com')), 'a StateError');
  });

  test('withStringKeys changes maps at every level', () {
    final value = withStringKeys(<Object?, Object?>{
      'clubs': <Object?>[
        <Object?, Object?>{'id': 'chess'},
        null,
      ],
    });

    expect(value, isA<Map<String, Object?>>());
    final clubs = (value! as Map<String, Object?>)['clubs']! as List<Object?>;
    expect(clubs.first, isA<Map<String, Object?>>());
    expect(value, {
      'clubs': [
        {'id': 'chess'},
        null,
      ],
    });
    expect(withStringKeys('text'), 'text');
  });
}
