import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/analysis/library_scope.dart';
import 'package:wonzy_firebase_generator/src/analysis/rule_reader.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// Reads the type of one field. Throws when it cannot be stored.
final class TypeReader {
  /// Reads the type of [element], which messages call [fieldName].
  const TypeReader(this._scope, this.element, this.fieldName);

  final LibraryScope _scope;

  /// The field or parameter with the type.
  final Element element;

  /// Such as `Club.name`.
  final String fieldName;

  /// The spec of [type].
  TypeSpec read(DartType type) => _read(type, type);

  TypeSpec _read(DartType type, DartType whole) {
    if (type is InvalidType) {
      throw invalid(
        element,
        '$fieldName has a type that cannot be found.',
        fix:
            'Import it, or $ignoreHint. A class that another generator writes '
            'cannot be the type of a field.',
      );
    }
    final isNullable = type.nullabilitySuffix == NullabilitySuffix.question;
    if (type.isDartCoreList || type.isDartCoreSet) _checkName(type.element!);
    final scalar = _scalarKindOf(type);
    if (scalar != null) {
      return ScalarTypeSpec(
        scalar,
        typeCode: _typeCode(type),
        isNullable: isNullable,
      );
    }
    return switch (type) {
      InterfaceType(isDartCoreList: true, typeArguments: [final item]) =>
        ListTypeSpec(_readItem(item, whole), isNullable: isNullable),
      InterfaceType(isDartCoreSet: true, typeArguments: [final item]) =>
        SetTypeSpec(_readItem(item, whole), isNullable: isNullable),
      InterfaceType(
        isDartCoreMap: true,
        typeArguments: [final key, final value],
      )
          when key.isDartCoreString && !_isNullable(key) =>
        MapTypeSpec(_read(value, whole), isNullable: isNullable),
      InterfaceType(:final EnumElement element) => EnumTypeSpec(
        _codeForEnum(element, type),
        typeCode: _typeCode(type),
        isNullable: isNullable,
      ),
      InterfaceType(:final ClassElement element)
          when FireAnnotation.model.valueOn(element) != null =>
        ModelTypeSpec(
          _codeForModel(element),
          hasRules: hasRules(element),
          isNullable: isNullable,
        ),
      _ => throw _unsupported(type, whole),
    };
  }

  /// Generated code writes the names of these types without a prefix. `Map` is
  /// checked for every model.
  void _checkName(Element type) {
    final name = type.displayName;
    if (_scope.lookup(name) == type) return;
    throw invalid(
      element,
      '$fieldName needs the `$name` of dart:core, but in its library this name '
      'means something else.',
      fix: 'Rename the other `$name`, or import it with a prefix.',
    );
  }

  /// Firestore rejects a list directly inside of a list when it is written.
  TypeSpec _readItem(DartType item, DartType whole) {
    final spec = _read(item, whole);
    if (spec is! ListTypeSpec && spec is! SetTypeSpec) return spec;
    throw invalid(
      element,
      '$fieldName has the type `$whole`, a list of lists, which Firestore '
      'cannot store.',
      fix:
          'Put the inner list into a class with @FireModel() or into a map, '
          'or $ignoreHint.',
    );
  }

  String _codeFor(InterfaceElement element) => _namesOf(element).first.code;

  /// The code of [type] itself, without a question mark.
  ///
  /// `dynamic` is written as `Object?`, which accepts the same values.
  String _typeCode(DartType type) {
    if (type is DynamicType) return 'Object?';
    if (type is! InterfaceType) throw _unsupported(type, type);
    final InterfaceType(:element, :typeArguments) = type;
    final arguments = typeArguments.map((type) {
      final code = _typeCode(type);
      return _isNullable(type) ? '$code?' : code;
    });
    final code = _codeFor(element);
    return arguments.isEmpty ? code : '$code<${arguments.join(', ')}>';
  }

  List<ScopedName> _namesOf(InterfaceElement element) {
    final names = _scope.namesOf(element).toList();
    if (names.isNotEmpty) return names;
    if (_scope.generatedNames[element.displayName] case final model?) {
      throw invalid(
        this.element,
        '$fieldName needs the `${element.name}` of ${element.library.uri}, but '
        'this is also the name of a class that is generated for $model.',
        fix: 'Import `${element.name}` with a prefix, or rename $model.',
      );
    }
    throw invalid(
      this.element,
      '$fieldName needs `${element.name}`, which its library does not import.',
      fix: 'Import ${element.library.uri}.',
    );
  }

  /// The name of a model whose generated code can be used under that name too.
  String _codeForModel(ClassElement element) {
    final names = _namesOf(element);
    final model = element.displayName;
    final generated = [converterOf(model), fieldRefOf(model)];
    bool isClear(ScopedName name, String generated) =>
        name.librariesOf(generated).singleOrNull == element.library;
    for (final name in names) {
      if (generated.every((generated) => isClear(name, generated))) {
        return name.code;
      }
    }
    final ScopedName(:code, :librariesOf) = names.first;
    final missing = generated.firstWhere((it) => !isClear(names.first, it));
    final libraries = librariesOf(missing);
    if (!libraries.contains(element.library)) {
      throw invalid(
        this.element,
        '$fieldName needs `$missing`, but the import of `$code` hides it.',
        fix: 'Add `$missing` to the `show` of the import, or of the export.',
      );
    }
    final uris = libraries.map((library) => '${library.uri}').toList()..sort();
    throw invalid(
      this.element,
      '$fieldName needs `$missing`, which exists in '
      '${uris.join(' and in ')}.',
      fix: 'Import `$model` with a prefix.',
    );
  }

  /// `Setting.values` has one type, whatever the type arguments of a value are.
  String _codeForEnum(EnumElement element, InterfaceType type) {
    final code = _codeFor(element);
    final types = element.library.typeSystem;
    final item = types.instantiateInterfaceToBounds(
      element: element,
      nullabilitySuffix: NullabilitySuffix.none,
    );
    if (types.isSubtypeOf(item, type)) return code;
    throw invalid(
      this.element,
      '$fieldName has the type `$type`, but `$code.values` is a '
      '`List<$item>`.',
      fix: 'Use the type `$item`, or $ignoreHint.',
    );
  }

  Exception _unsupported(DartType type, DartType whole) {
    final inside = type == whole ? '' : ' in `$whole`';
    final element = type.element;
    if (element != null && FireAnnotation.collection.valueOn(element) != null) {
      return invalid(
        this.element,
        '$fieldName has the unsupported type `$type`$inside.',
        fix:
            'The documents of `${element.name}` have a collection of their '
            'own. Store their id as a String, copy what you need into a class '
            'with @FireModel(), or $ignoreHint.',
      );
    }
    // Nobody can annotate a class of somebody else.
    final canBeModel =
        element is ClassElement &&
        !element.library.isInSdk &&
        packageOf(element) == packageOf(_scope.library);
    return invalid(
      this.element,
      '$fieldName has the unsupported type `$type`$inside.',
      fix: canBeModel
          ? 'Annotate `${element.name}` with @FireModel(), or $ignoreHint.'
          : 'Use a supported type, or $ignoreHint.',
    );
  }
}

bool _isNullable(DartType type) =>
    type.nullabilitySuffix == NullabilitySuffix.question;

/// The SDK declares its types in both, which is no part of its API.
const _firestorePackages = {
  'cloud_firestore',
  'cloud_firestore_platform_interface',
};

ScalarKind? _scalarKindOf(DartType type) {
  if (type.isDartCoreString) return ScalarKind.string;
  if (type.isDartCoreInt) return ScalarKind.integer;
  if (type.isDartCoreDouble) return ScalarKind.decimal;
  if (type.isDartCoreNum) return ScalarKind.number;
  if (type.isDartCoreBool) return ScalarKind.boolean;
  if (type is! InterfaceType) return null;
  final element = type.element;
  if (element.library.isDartCore) {
    return element.name == 'DateTime' ? ScalarKind.dateTime : null;
  }
  if (!isInPackage(element, _firestorePackages)) return null;
  return switch (element.name) {
    'GeoPoint' => ScalarKind.geoPoint,
    'Blob' => ScalarKind.blob,
    'DocumentReference' when _isPlainReference(type) => ScalarKind.reference,
    _ => null,
  };
}

/// Whether the SDK returns such a reference: one without a converter, which is
/// a `DocumentReference<Map<String, dynamic>>`.
bool _isPlainReference(InterfaceType type) => switch (type.typeArguments) {
  [DynamicType()] => true,
  [final data] when data.isDartCoreObject => true,
  [
    InterfaceType(isDartCoreMap: true, typeArguments: [final key, final value]),
  ] =>
    key.isDartCoreString &&
        (value is DynamicType || value.isDartCoreObject && _isNullable(value)),
  _ => false,
};
