import 'package:analyzer/dart/element/element.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/argument_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/collection_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/diagnostics.dart';
import 'package:wonzy_firebase_generator/src/analysis/library_scope.dart';
import 'package:wonzy_firebase_generator/src/analysis/model_property.dart';
import 'package:wonzy_firebase_generator/src/analysis/name_checker.dart';
import 'package:wonzy_firebase_generator/src/analysis/redirect_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/rule_reader.dart';
import 'package:wonzy_firebase_generator/src/analysis/type_reader.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// The models of [library], in the order of their declaration.
///
/// Throws at the first one that cannot be generated.
List<ModelSpec> readModels(LibraryElement library) {
  final models = {
    for (final element in library.children)
      element: ?_readModel(element, library),
  };
  checkAccessors({
    for (final MapEntry(key: element, value: model) in models.entries)
      if (element is ClassElement) element: ?model.collection,
  });
  return models.values.toList();
}

ModelSpec? _readModel(Element element, LibraryElement library) {
  final collection = FireAnnotation.collection.valueOn(element);
  final model = FireAnnotation.model.valueOn(element);
  if (collection == null && model == null) return null;
  final name = element.displayName;
  if (element is! ClassElement) {
    throw invalid(
      element,
      '$name is not a class.',
      fix: 'Use @FireCollection and @FireModel on classes only.',
    );
  }
  if (collection != null && model != null) {
    throw invalid(
      element,
      '$name has both @FireCollection and @FireModel.',
      fix:
          'Keep one. A document that is copied into another one needs a class '
          'of its own, because the copy has no document id.',
    );
  }
  if (name.startsWith('_')) {
    throw invalid(
      element,
      '$name is private, and so would be the classes that are generated for '
      'it.',
      fix: 'Make it public.',
    );
  }
  final scope = LibraryScope(library);
  checkNames(
    element,
    scope,
    isCollection: collection != null,
    hasRules: hasRules(element),
  );
  return _ModelReader(
    element,
    scope,
    collection == null ? null : readCollection(element, collection, scope),
  ).read();
}

final class _ModelReader {
  _ModelReader(this._class, this._scope, this._collection);

  final ClassElement _class;
  final LibraryScope _scope;
  final CollectionSpec? _collection;

  late final Map<ConstructorElement, String> _redirects = redirectsOf(_class);

  String get _name => _class.displayName;

  ModelSpec read() {
    _checkClass();
    final constructor = _constructor();
    final properties = _properties(constructor);
    final idField = _idField(properties);
    checkLimitPlaces(_class, properties);
    properties
        .where((property) => property == idField || property.isIgnored)
        .forEach(checkHasNoLimits);
    final fields = {
      for (final property in properties)
        if (property != idField && !property.isIgnored)
          property.name: _field(property),
    };
    _checkStoredNames(properties, fields);
    final arguments = ArgumentReader(
      _class,
      properties,
      idField,
      fields,
    ).read(constructor);
    if (fields.isEmpty && idField == null) {
      throw invalid(
        _class,
        '$_name has no field that can be stored.',
        fix: 'Add a field and a constructor parameter with the same name.',
      );
    }
    return ModelSpec(
      name: _name,
      collection: _collection,
      idField: idField?.name,
      fields: fields.values.toList(),
      arguments: arguments,
      hasRules: _collection == null && hasRules(_class),
      usesDeprecated: [
        _class,
        constructor,
        for (final property in properties)
          if (!property.isIgnored) ...[
            ?property.parameter,
            if (property != idField) property.element,
          ],
      ].any((element) => element.metadata.hasDeprecated),
    );
  }

  void _checkClass() {
    if (_class.typeParameters.isNotEmpty) {
      throw invalid(
        _class,
        '$_name has type parameters, so the types of its fields are not known.',
        fix: 'Remove them, or annotate a class without type parameters.',
      );
    }
    for (final parent in _parentsOf(_class)) {
      // The summary of the SDK does not say what is a field.
      if (parent.library.isInSdk) continue;
      for (final field in parent.fields) {
        final name = field.name;
        if (name == null || field.isStatic || !_isDeclared(field)) continue;
        if (name.startsWith('_') || _class.getField(name) != null) continue;
        throw invalid(
          _class,
          '$_name inherits the field `$name` from ${parent.name}.',
          fix: 'Declare it in $_name: inherited fields are not supported.',
        );
      }
    }
  }

  ConstructorElement _constructor() {
    final constructor = _class.unnamedConstructor;
    if (constructor == null) {
      throw invalid(
        _class,
        '$_name has no unnamed constructor.',
        fix: 'Add one with a parameter for every field.',
      );
    }
    if (_class.isAbstract && !constructor.isFactory) {
      throw invalid(
        _class,
        '$_name is abstract, so generated code cannot create it.',
        fix: 'Annotate a class that can be created.',
      );
    }
    _checkVariants(constructor);
    return constructor;
  }

  /// A factory can return an object of another class, with fields that the
  /// unnamed constructor knows nothing of.
  ///
  /// What a factory with a body creates is not known. It is taken for an object
  /// of the class itself, if there can be one.
  void _checkVariants(ConstructorElement unnamed) {
    final variants = {
      if (!_redirects.containsKey(unnamed) && _class.isConstructable) _name,
      ..._redirects.values,
    };
    if (variants.length < 2) return;
    final names = variants.map((name) => 'a `$name`').join(' or ');
    throw invalid(
      _class,
      '$_name can be $names, but only the fields of its unnamed constructor '
      'would be stored.',
      fix:
          'Use one class with the fields of all variants, and an enum that '
          'tells which one it is.',
    );
  }

  List<ModelProperty> _properties(ConstructorElement constructor) {
    final parameters = {
      for (final parameter in constructor.formalParameters)
        parameter.displayName: parameter,
    };
    final fields = {
      for (final field in _class.fields)
        if (!field.isStatic && _isDeclared(field) && _hasOwnPlace(field))
          field.displayName: field,
    };
    final declaredByParameter = {
      for (final field in _class.fields)
        if (!field.isStatic && _isDeclared(field) && !_hasOwnPlace(field))
          field.displayName,
    };
    // freezed writes a field for every parameter of such a constructor.
    final isFreezedFactory =
        isFreezed(_class) && _redirects.containsKey(constructor);
    return [
      for (final MapEntry(key: name, value: field) in fields.entries)
        ModelProperty.read(
          field,
          className: _name,
          parameter: parameters[name],
        ),
      for (final MapEntry(key: name, value: parameter) in parameters.entries)
        if (declaredByParameter.contains(name) ||
            constructor.isFactory &&
                !fields.containsKey(name) &&
                (isFreezedFactory || _isAbstract(name)))
          ModelProperty.read(parameter, className: _name, parameter: parameter),
    ];
  }

  /// Whether the class has a getter [name] that the object of a factory
  /// implements. Any other getter calculates its value.
  bool _isAbstract(String name) =>
      switch (_class.getInterfaceMember(Name(_class.library.uri, name))) {
        final GetterElement getter => getter.isAbstract,
        _ => false,
      };

  /// The property with the document id: the one with `@FireId()`, or else a
  /// `String` named `id`.
  ModelProperty? _idField(List<ModelProperty> properties) {
    final marked = properties.where((property) => property.isId).toList();
    if (_collection == null) {
      if (marked.isEmpty) return null;
      throw invalid(
        marked.first.element,
        '${marked.first.fullName} has @FireId(), but a map inside of a '
        'document has no id.',
        fix: 'Remove @FireId().',
      );
    }
    if (marked.length > 1) {
      throw invalid(
        marked[1].element,
        '$_name has @FireId() on `${marked[0].name}` and on '
        '`${marked[1].name}`.',
        fix: 'Keep one: a document has one id.',
      );
    }
    if (marked.isEmpty) {
      return properties
          .where((property) => property.name == 'id')
          .where((property) => property.type.isDartCoreString)
          .where((property) => !property.isField)
          .firstOrNull;
    }
    final id = marked.single;
    if (!id.type.isDartCoreString) {
      throw invalid(
        id.element,
        '${id.fullName} has the type `${id.type}`, but a document id is a '
        'String.',
        fix: 'Change the type to String.',
      );
    }
    return id;
  }

  FieldSpec _field(ModelProperty property) {
    final ModelProperty(:element, :fullName, :name, :storedName) = property;
    if (name.startsWith('_')) {
      throw invalid(
        element,
        '$fullName is private.',
        fix: 'Make it public, or $ignoreHint.',
      );
    }
    if (storedName != null &&
        (storedName.isEmpty || _reservedName.hasMatch(storedName))) {
      throw invalid(
        element,
        '$fullName has the stored name `$storedName`, which Firestore does not '
        'allow.',
        fix: 'Use a name that is not empty and not like `__name__`.',
      );
    }
    _checkMember(property);
    final type = TypeReader(_scope, element, fullName).read(property.type);
    final field = FieldSpec(
      name: name,
      storedName: storedName ?? name,
      type: type,
      limits: readLimits(property, type),
    );
    _checkMetaField(property, field);
    return field;
  }

  /// The package writes some fields itself, and a document that the model
  /// cannot read would be the result.
  ///
  /// `FireConfig` can rename them when the app runs, which is not known here.
  void _checkMetaField(ModelProperty property, FieldSpec field) {
    final collection = _collection;
    if (collection == null) return;
    final written = switch (field.storedName) {
      'createdAt' || 'updatedAt' => (ScalarKind.dateTime, 'DateTime'),
      'isDeleted' when collection.softDelete => (ScalarKind.boolean, 'bool'),
      'deletedAt' when collection.softDelete => (
        ScalarKind.dateTime,
        'DateTime',
      ),
      'deletedBy' when collection.softDelete => (ScalarKind.string, 'String'),
      _ => null,
    };
    if (written == null) return;
    final (expected, type) = written;
    if (field.type case ScalarTypeSpec(:final kind) when kind == expected) {
      // The value of the model is not written, so it must not fail a write.
      return checkHasNoLimits(property);
    }
    throw invalid(
      property.element,
      '${property.fullName} has the type `${property.type}`, but the package '
      'writes a `$type` to `${field.storedName}` of every document.',
      fix:
          'Use `$type?`, or store the field under another name with '
          '@FireField(name: ...).',
    );
  }

  /// The field becomes a getter of a class that has members already.
  void _checkMember(ModelProperty property) {
    final ModelProperty(:element, :fullName, :name, :storedName) = property;
    final base = _collection == null ? 'MapFieldRef' : 'TypedFields';
    final parent = _scope.lookup(base);
    if (parent is! ClassElement) return;
    if (parent.getInterfaceMember(Name(null, name)) == null) return;
    throw invalid(
      element,
      '$fullName cannot become a getter of the generated fields: `$base` has '
      'a member `$name` already.',
      fix:
          'Give it another name in Dart and keep the stored one with '
          "@FireField(name: '${storedName ?? name}').",
    );
  }

  void _checkStoredNames(
    List<ModelProperty> properties,
    Map<String, FieldSpec> fields,
  ) {
    final owners = <String, ModelProperty>{};
    for (final property in properties) {
      final storedName = fields[property.name]?.storedName;
      if (storedName == null) continue;
      final owner = owners[storedName];
      if (owner != null) {
        throw invalid(
          property.element,
          '${owner.fullName} and ${property.fullName} are both stored as '
          '`$storedName`.',
          fix: 'Give one of them another name with @FireField(name: ...).',
        );
      }
      owners[storedName] = property;
    }
  }
}

final _reservedName = RegExp(r'^__.*__$');

/// The superclasses and mixins whose fields an instance of [element] has.
Iterable<InterfaceElement> _parentsOf(InterfaceElement element) sync* {
  for (final type in [?element.supertype, ...element.mixins]) {
    yield type.element;
    yield* _parentsOf(type.element);
  }
}

/// Whether [field] is a variable. A getter or setter has a field too, but there
/// the accessor is what the source contains.
bool _isDeclared(FieldElement field) =>
    field.getter?.firstFragment.nameOffset == null &&
    field.setter?.firstFragment.nameOffset == null;

/// Whether the source contains [field] itself, and not only a parameter that
/// declares it: `class Club(final String name);`.
bool _hasOwnPlace(FieldElement field) => field.firstFragment.nameOffset != null;
