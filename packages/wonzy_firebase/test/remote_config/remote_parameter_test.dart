import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/remote_config.dart';
import 'package:wonzy_firebase/src/remote_config/remote_parameter.dart'
    show readParameter;

enum _Theme { light, dark }

int _size(Map<String, Object?> json) => json['size']! as int;

void main() {
  void fits<T>(RemoteParameter<T> parameter, Map<String, T> values) {
    for (final MapEntry(key: text, value: expected) in values.entries) {
      test('$text fits ${parameter.runtimeType}', () {
        expect(readParameter(parameter, text), expected);
      });
    }
  }

  void doesNotFit(RemoteParameter<Object?> parameter, List<String> texts) {
    for (final text in texts) {
      test('"$text" does not fit ${parameter.runtimeType}', () {
        expect(() => readParameter(parameter, text), throwsA(anything));
      });
    }
  }

  const flag = RemoteBool('a', defaultValue: false);
  fits(flag, {
    'true': true,
    'True': true,
    '1': true,
    'false': false,
    'FALSE': false,
    '0': false,
  });
  doesNotFit(flag, ['', 'yes', '2', 'null']);

  const whole = RemoteInt('a', defaultValue: 0);
  fits(whole, {
    '12': 12,
    '-3': -3,
    '5.0': 5,
    '1e3': 1000,
    '9007199254740992': 9007199254740992,
    // 2^60, which only an integer holds for sure.
    '1152921504606846976': 1152921504606846976,
  });
  doesNotFit(whole, [
    '',
    '2.5',
    'many',
    'true',
    '0x1F',
    'NaN',
    'Infinity',
    '1e30',
  ]);

  const number = RemoteDouble('a', defaultValue: 0);
  fits(number, {'2.5': 2.5, '3': 3.0, '-1e3': -1000.0});
  doesNotFit(number, ['', 'many', 'NaN', 'Infinity']);

  const text = RemoteString('a', defaultValue: 'x');
  fits(text, {'': '', 'Hello': 'Hello', '12': '12'});

  const theme = RemoteEnum(
    'a',
    values: _Theme.values,
    defaultValue: _Theme.light,
  );
  fits(theme, {'dark': _Theme.dark, 'light': _Theme.light});
  doesNotFit(theme, ['', 'Dark', '_Theme.dark', 'sepia']);

  const model = RemoteJson('a', decode: _size, defaultValue: 0);
  fits(model, {'{"size": 3}': 3});
  doesNotFit(model, ['', '{', '[1]', '"text"', 'null', '{}', '{"size": "3"}']);

  test('a model can be null', () {
    const parameter = RemoteJson<int?>('a', decode: _size, defaultValue: null);

    expect(parameter.defaultValue, isNull);
    expect(readParameter(parameter, '{"size": 3}'), 3);
  });
}
