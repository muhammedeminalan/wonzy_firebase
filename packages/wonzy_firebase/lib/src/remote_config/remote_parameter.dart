import 'dart:convert';

import 'package:meta/meta.dart';

/// A parameter of Remote Config: its name in the console, its type, and the
/// value that counts until the console has another one.
///
/// Declare each parameter once, as a constant:
///
/// ```dart
/// const maxMembers = RemoteInt('max_members', defaultValue: 30);
/// ```
@immutable
sealed class RemoteParameter<T> {
  const RemoteParameter(this.name, {required this.defaultValue});

  /// The name in the console.
  final String name;

  /// The value before the first fetch, when the console has no value, and when
  /// its value does not fit the type.
  final T defaultValue;

  /// Throws when [text] does not fit.
  T _read(String text);
}

/// Reads [text], the value of [parameter] in the console.
///
/// Throws when it does not fit. Not a part of the public API.
T readParameter<T>(RemoteParameter<T> parameter, String text) =>
    parameter._read(text);

/// A parameter of the type Boolean.
///
/// Reads `true` and `false` in any case, and `1` and `0`.
final class RemoteBool extends RemoteParameter<bool> {
  /// Declares the parameter [name].
  const RemoteBool(super.name, {required super.defaultValue});

  @override
  bool _read(String text) => switch (text.toLowerCase()) {
    'true' || '1' => true,
    'false' || '0' => false,
    _ => throw FormatException('not a boolean', text),
  };
}

/// A parameter of the type Number that is a whole number.
///
/// `5.0` and `1e3` fit too, `2.5` does not.
final class RemoteInt extends RemoteParameter<int> {
  /// Declares the parameter [name].
  const RemoteInt(super.name, {required super.defaultValue});

  @override
  int _read(String text) {
    // Without the radix it would take `0x1F`, which the console does not know.
    final whole = int.tryParse(text, radix: 10);
    if (whole != null) return whole;
    final number = double.tryParse(text);
    // 2^53. Above that a double is not exact.
    const max = 9007199254740992;
    if (number == null || number.abs() > max || number % 1 != 0) {
      throw FormatException('not a whole number', text);
    }
    return number.toInt();
  }
}

/// A parameter of the type Number. `NaN` and `Infinity` do not fit.
final class RemoteDouble extends RemoteParameter<double> {
  /// Declares the parameter [name].
  const RemoteDouble(super.name, {required super.defaultValue});

  @override
  double _read(String text) {
    final value = double.tryParse(text);
    if (value == null || !value.isFinite) {
      throw FormatException('not a number', text);
    }
    return value;
  }
}

/// A parameter of the type String. Every value fits, the empty one too.
final class RemoteString extends RemoteParameter<String> {
  /// Declares the parameter [name].
  const RemoteString(super.name, {required super.defaultValue});

  @override
  String _read(String text) => text;
}

/// A parameter of the type String with the name of an enum value.
///
/// An app that was published before you added a value does not know it. It uses
/// the default and reports it, unless a condition in the console gives the new
/// value to new versions only.
final class RemoteEnum<T extends Enum> extends RemoteParameter<T> {
  /// Declares the parameter [name], which can be one of [values].
  const RemoteEnum(
    super.name, {
    required this.values,
    required super.defaultValue,
  });

  /// The values, such as `Theme.values`. Their [EnumName.name] is the text in
  /// the console.
  final List<T> values;

  @override
  T _read(String text) => values.firstWhere(
    (value) => value.name == text,
    orElse: () => throw FormatException('not one of the values', text),
  );
}

/// A parameter of the type JSON with an object, decoded to a model.
///
/// A list at the top does not fit: put it into an object.
final class RemoteJson<T> extends RemoteParameter<T> {
  /// Declares the parameter [name], which [decode] turns into a model.
  const RemoteJson(
    super.name, {
    required this.decode,
    required super.defaultValue,
  });

  /// Makes the model, for example `Banner.fromJson`. When it throws, the value
  /// does not fit.
  final T Function(Map<String, Object?> json) decode;

  @override
  T _read(String text) => decode(jsonDecode(text) as Map<String, Object?>);
}
