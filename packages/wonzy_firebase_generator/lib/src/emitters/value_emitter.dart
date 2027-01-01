import 'package:wonzy_firebase_generator/src/specs.dart';

// Every variable of the output starts with a dollar sign. The library of a
// model may have a constant or an import prefix called `value` or `model`, and
// the output uses both inside of its functions.

/// The code that reads a value of [type] with the `FireValueReader` [reader].
///
/// [isNullable] is not always that of [type]: a constructor may accept `null`
/// for a field that is never `null`.
String emitRead(TypeSpec type, String reader, {required bool isNullable}) {
  if (isNullable) return '$reader.orNull(${_reader(type, isNullable: false)})';
  final call = switch (type) {
    ScalarTypeSpec(:final kind) => '${_scalarReaders[kind]}()',
    EnumTypeSpec(:final code) => 'asEnum($code.values)',
    ListTypeSpec(:final item) => 'asList(${_itemReader(item)})',
    SetTypeSpec(:final item) => 'asSet(${_itemReader(item)})',
    MapTypeSpec(:final value) => 'asMap(${_itemReader(value)})',
    ModelTypeSpec(:final code) => 'asModel(${converterOf(code)}.fromFireMap)',
  };
  return '$reader.$call';
}

/// The code that reads a value of [type], or [defaultCode] when it is missing.
String emitReadOrDefault(
  TypeSpec type,
  String reader,
  String defaultCode, {
  required bool isNullable,
}) =>
    '$reader.orDefault($defaultCode, '
    '${_reader(type, isNullable: isNullable)})';

String _itemReader(TypeSpec type) => _reader(type, isNullable: type.isNullable);

String _reader(TypeSpec type, {required bool isNullable}) =>
    '(\$value) => ${emitRead(type, r'$value', isNullable: isNullable)}';

const Map<ScalarKind, String> _scalarReaders = {
  ScalarKind.string: 'asString',
  ScalarKind.integer: 'asInt',
  ScalarKind.decimal: 'asDouble',
  ScalarKind.number: 'asNum',
  ScalarKind.boolean: 'asBool',
  ScalarKind.dateTime: 'asDateTime',
  ScalarKind.geoPoint: 'asGeoPoint',
  ScalarKind.blob: 'asBlob',
  ScalarKind.reference: 'asReference',
};

/// The code that turns [value], an expression of [type], into something that
/// the runtime can store.
///
/// A `DateTime` stays one: the runtime makes a `Timestamp` of it, also inside
/// of lists and maps.
String emitWrite(TypeSpec type, String value) {
  final access = type.isNullable ? '$value?' : value;
  return switch (type) {
    _ when _isStoredAsIs(type) => value,
    EnumTypeSpec() || ModelTypeSpec() when type.isNullable =>
      'switch ($value) { final \$value? => ${_convert(type, r'$value')}, '
          'null => null }',
    EnumTypeSpec() || ModelTypeSpec() => _convert(type, value),
    ListTypeSpec(:final item) => '$access${_mapItems(item)}.toList()',
    SetTypeSpec(:final item) when _isStoredAsIs(item) => '$access.toList()',
    SetTypeSpec(:final item) => '$access${_mapItems(item)}.toList()',
    MapTypeSpec(value: final item) =>
      '$access.map((\$key, \$value) => '
          'MapEntry(\$key, ${emitWrite(item, r'$value')}))',
    ScalarTypeSpec() => value,
  };
}

/// Names the extension, because `x.name` and `x.toFireMap()` can be members of
/// the class or of an extension of the user.
String _convert(TypeSpec type, String value) => switch (type) {
  ModelTypeSpec(:final code) => '${converterOf(code)}($value).toFireMap()',
  _ => 'EnumName($value).name',
};

String _mapItems(TypeSpec item) =>
    '.map((\$value) => ${emitWrite(item, r'$value')})';

bool _isStoredAsIs(TypeSpec type) => switch (type) {
  ScalarTypeSpec() => true,
  ListTypeSpec(:final item) => _isStoredAsIs(item),
  MapTypeSpec(:final value) => _isStoredAsIs(value),
  SetTypeSpec() || EnumTypeSpec() || ModelTypeSpec() => false,
};
