import 'package:wonzy_firebase_generator/src/specs.dart';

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
    '(value) => ${emitRead(type, 'value', isNullable: isNullable)}';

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
    // `x.name` may be a member of the enum or of an extension of the user.
    EnumTypeSpec(isNullable: false) => 'EnumName($value).name',
    EnumTypeSpec() =>
      'switch ($value) { final value? => EnumName(value).name, null => null }',
    ListTypeSpec(:final item) => '$access${_mapItems(item)}.toList()',
    SetTypeSpec(:final item) when _isStoredAsIs(item) => '$access.toList()',
    SetTypeSpec(:final item) => '$access${_mapItems(item)}.toList()',
    MapTypeSpec(value: final item) =>
      '$access.map((key, value) => MapEntry(key, ${emitWrite(item, 'value')}))',
    ModelTypeSpec() => '$access.toFireMap()',
    ScalarTypeSpec() => value,
  };
}

String _mapItems(TypeSpec item) =>
    '.map((value) => ${emitWrite(item, 'value')})';

bool _isStoredAsIs(TypeSpec type) => switch (type) {
  ScalarTypeSpec() => true,
  ListTypeSpec(:final item) => _isStoredAsIs(item),
  MapTypeSpec(:final value) => _isStoredAsIs(value),
  SetTypeSpec() || EnumTypeSpec() || ModelTypeSpec() => false,
};
