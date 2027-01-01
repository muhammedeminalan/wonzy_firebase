import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/default_value_code.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_property.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// Decides what generated code passes to a constructor.
final class ArgumentReader {
  /// Reads the constructor of a class with [_properties].
  ///
  /// [_fields] has the spec of every stored one under its name in Dart.
  ArgumentReader(this._class, this._properties, this._idField, this._fields);

  final ClassElement _class;
  final List<ModelProperty> _properties;
  final ModelProperty? _idField;
  final Map<String, FieldSpec> _fields;

  /// The arguments for [constructor], without those that can be left out.
  List<ArgumentSpec> read(ConstructorElement constructor) {
    _checkEveryFieldIsSet();
    final arguments = <ArgumentSpec>[];
    // Positional arguments in front of one that is passed cannot be left out.
    var omitted = <ArgumentSpec>[];
    for (final parameter in constructor.formalParameters) {
      final name = parameter.displayName;
      final label = parameter.isNamed ? name : null;
      final field = _fields[name];
      if (field == null && name != _idField?.name) {
        _checkNothingIsLost(parameter);
        if (parameter.isRequired) {
          arguments.add(_fixedArgument(parameter, label));
        } else if (parameter.isPositional) {
          omitted.add(_fixedArgument(parameter, label));
        }
        continue;
      }
      if (parameter.isPositional) {
        arguments.addAll(omitted);
        omitted = [];
      }
      _checkType(parameter);
      arguments.add(
        field == null
            ? IdArgument(label)
            : _fieldArgument(parameter, label, field),
      );
    }
    return arguments;
  }

  void _checkEveryFieldIsSet() {
    for (final property in _properties) {
      if (property.parameter != null || property.isIgnored) continue;
      final element = property.element;
      final isFixed =
          element is FieldElement && element.isFinal && element.hasInitializer;
      throw invalid(
        element,
        '${property.fullName} has no constructor parameter with the same name.',
        fix: isFixed
            ? 'Its value never changes: $ignoreHint.'
            : 'Add `this.${property.name}` to the constructor, or $ignoreHint.',
      );
    }
  }

  /// A parameter that is left out may be the only place for a value that the
  /// class has under the same name, such as `super.nick`.
  void _checkNothingIsLost(FormalParameterElement parameter) {
    final name = parameter.displayName;
    if (_properties.any((property) => property.name == name)) return;
    final member = _class.getInterfaceMember(Name(_class.library.uri, name));
    if (member is! GetterElement) return;
    throw invalid(
      parameter,
      '${_class.name}.$name is not a field of ${_class.name}, so what the '
      'constructor gets for it would not be stored.',
      fix: 'Declare `$name` as a field, or give the parameter another name.',
    );
  }

  void _checkType(FormalParameterElement parameter) {
    final property = _properties.firstWhere(
      (property) => property.name == parameter.displayName,
    );
    final types = _class.library.typeSystem;
    if (types.promoteToNonNull(parameter.type) ==
        types.promoteToNonNull(property.type)) {
      return;
    }
    throw invalid(
      parameter,
      '${property.fullName} has the type `${property.type}`, but its '
      'constructor parameter has the type `${parameter.type}`.',
      fix: 'Use the same type for both.',
    );
  }

  FieldArgument _fieldArgument(
    FormalParameterElement parameter,
    String? label,
    FieldSpec field,
  ) {
    final isNullable = _acceptsNull(parameter);
    final defaultCode = _defaultCode(parameter);
    if (parameter.isOptional && !isNullable && defaultCode == null) {
      throw invalid(
        parameter,
        '${_class.name}.${field.name} is optional, but it has no default value '
        'in the constructor.',
        fix:
            'Make it required or nullable, or give it a default value. In a '
            'class of freezed, that is @Default(...).',
      );
    }
    return FieldArgument(
      label,
      field: field,
      isNullable: isNullable,
      defaultCode: defaultCode,
    );
  }

  /// The argument for a parameter that no stored value belongs to.
  FixedArgument _fixedArgument(
    FormalParameterElement parameter,
    String? label,
  ) {
    final defaultCode = _defaultCode(parameter);
    if (defaultCode != null) return FixedArgument(label, defaultCode);
    if (_acceptsNull(parameter)) return FixedArgument(label, 'null');
    final name = parameter.displayName;
    if (_properties.any((property) => property.name == name)) {
      throw invalid(
        parameter,
        '${_class.name}.$name is ignored, but the constructor cannot leave it '
        'out.',
        fix: 'Give the parameter a default value or a type that can be null.',
      );
    }
    throw invalid(
      parameter,
      'The constructor of ${_class.name} needs `$name`, but there is no field '
      'with this name.',
      fix: 'Name the parameter like its field, or make it optional.',
    );
  }

  String? _defaultCode(FormalParameterElement parameter) {
    final freezedCode = freezedDefaultOf(parameter);
    final code =
        parameter.defaultValueCode ??
        (freezedCode == null ? null : constantCode(freezedCode));
    if (code == null) return null;
    return defaultValueCode(
      code,
      className: _class.displayName,
      staticNames: {
        for (final field in _class.fields)
          if (field.isStatic) ?field.name,
        for (final method in _class.methods)
          if (method.isStatic) ?method.name,
      },
    );
  }
}

bool _acceptsNull(FormalParameterElement parameter) =>
    parameter.type.nullabilitySuffix == NullabilitySuffix.question;
