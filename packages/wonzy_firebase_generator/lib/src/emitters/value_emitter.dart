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
String emitWrite(TypeSpec type, String value) => switch (type) {
  EnumTypeSpec() => emitWriteNonNull(type, value),
  _ when !type.isNullable || _isStoredAsIs(type) => emitWriteNonNull(
    type,
    value,
  ),
  ModelTypeSpec() =>
    'switch ($value) { final \$value? => '
        '${emitWriteNonNull(type, r'$value')}, null => null }',
  _ => emitWriteNonNull(type, '$value?'),
};

/// Like [emitWrite], for a [value] that is not `null` whatever [type] says.
String emitWriteNonNull(TypeSpec type, String value) => switch (type) {
  _ when _isStoredAsIs(type) => value,
  // `x.name` and `x.toFireMap()` can be members of the class or of an extension
  // of the user. So can `EnumName`, which the runtime therefore calls.
  EnumTypeSpec() => '$enumWriter($value)',
  ModelTypeSpec(:final code) => '${converterOf(code)}($value).toFireMap()',
  SetTypeSpec(:final item) when _isStoredAsIs(item) => '$value.toList()',
  ListTypeSpec(:final item) ||
  SetTypeSpec(:final item) => '$value.map(${_writer(item)}).toList()',
  MapTypeSpec(value: final item) =>
    '$value.map((\$key, \$value) => '
        'MapEntry(\$key, ${emitWrite(item, r'$value')}))',
  ScalarTypeSpec() => value,
};

/// The function of the runtime that turns an enum, or `null`, into what is
/// stored.
const enumWriter = 'FireValueReader.nameOf';

String _writer(TypeSpec type) => type is EnumTypeSpec
    ? enumWriter
    : '(\$value) => ${emitWrite(type, r'$value')}';

bool _isStoredAsIs(TypeSpec type) => switch (type) {
  ScalarTypeSpec() => true,
  ListTypeSpec(:final item) => _isStoredAsIs(item),
  MapTypeSpec(:final value) => _isStoredAsIs(value),
  SetTypeSpec() || EnumTypeSpec() || ModelTypeSpec() => false,
};
