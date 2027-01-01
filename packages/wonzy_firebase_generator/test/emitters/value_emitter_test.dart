import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/emitters/value_emitter.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

const _string = ScalarTypeSpec(
  ScalarKind.string,
  typeCode: 'String',
  isNullable: false,
);
const _color = EnumTypeSpec('Color', typeCode: 'Color', isNullable: false);

void main() {
  test('every scalar has its own reader and is stored as it is', () {
    final calls = {
      for (final kind in ScalarKind.values)
        kind: emitRead(
          ScalarTypeSpec(kind, typeCode: '', isNullable: false),
          'field',
          isNullable: false,
        ),
    };

    expect(calls, {
      ScalarKind.string: 'field.asString()',
      ScalarKind.integer: 'field.asInt()',
      ScalarKind.decimal: 'field.asDouble()',
      ScalarKind.number: 'field.asNum()',
      ScalarKind.boolean: 'field.asBool()',
      ScalarKind.dateTime: 'field.asDateTime()',
      ScalarKind.geoPoint: 'field.asGeoPoint()',
      ScalarKind.blob: 'field.asBlob()',
      ScalarKind.reference: 'field.asReference()',
    });
    for (final kind in ScalarKind.values) {
      expect(
        emitWrite(ScalarTypeSpec(kind, typeCode: '', isNullable: true), 'x'),
        'x',
      );
    }
  });

  test('a parameter decides whether null is read, not the field', () {
    expect(
      emitRead(_string, 'field', isNullable: true),
      r'field.orNull(($value) => $value.asString())',
    );
    expect(
      emitReadOrDefault(_string, 'field', "'a'", isNullable: false),
      r"field.orDefault('a', ($value) => $value.asString())",
    );
    expect(
      emitReadOrDefault(_string, 'field', "'a'", isNullable: true),
      r"field.orDefault('a', ($value) => "
      r'$value.orNull(($value) => $value.asString()))',
    );
  });

  test('lists and maps are copied only when their items change', () {
    const strings = ListTypeSpec(_string, isNullable: false);
    const colors = ListTypeSpec(_color, isNullable: false);

    expect(emitWrite(strings, 'x'), 'x');
    expect(emitWrite(const MapTypeSpec(strings, isNullable: false), 'x'), 'x');
    expect(
      emitWrite(colors, 'x'),
      r'x.map(($value) => EnumName($value).name).toList()',
    );
    expect(
      emitWrite(const MapTypeSpec(colors, isNullable: true), 'x'),
      r'x?.map(($key, $value) => MapEntry($key, '
      r'$value.map(($value) => EnumName($value).name).toList()))',
    );
  });

  test('a set is stored as a list', () {
    expect(
      emitWrite(const SetTypeSpec(_string, isNullable: false), 'x'),
      'x.toList()',
    );
    expect(
      emitWrite(const SetTypeSpec(_color, isNullable: true), 'x'),
      r'x?.map(($value) => EnumName($value).name).toList()',
    );
  });

  test('a model of another import keeps its prefix', () {
    const address = ModelTypeSpec('a.Address', isNullable: false);

    expect(
      emitRead(address, 'field', isNullable: false),
      'field.asModel(a.AddressFireModel.fromFireMap)',
    );
    expect(emitWrite(address, 'x'), 'a.AddressFireModel(x).toFireMap()');
  });
}
