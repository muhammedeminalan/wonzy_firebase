import 'package:wonzy_firebase_generator/src/emitters/dart_string.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

/// The class for the [collection] of [model], and the extension with its
/// accessor.
String emitCollection(ModelSpec model, CollectionSpec collection) {
  final ModelSpec(:name) = model;
  final CollectionSpec(:path, :softDelete, :accessor, :metaFields) = collection;
  final times = switch ((
    metaFields.contains(MetaField.createdAt),
    metaFields.contains(MetaField.updatedAt),
  )) {
    (true, true) => '',
    (true, false) => 'times: FireTimes.created,',
    (false, true) => 'times: FireTimes.updated,',
    (false, false) => 'times: FireTimes.none,',
  };
  final ids = path.parentIds;
  final parent = softDelete ? 'TypedSoftDeleteCollection' : 'TypedCollection';
  final required = ids.map((id) => 'required String $id').toList();
  final entries = ids.map((id) => "'$id': $id").join(', ');
  final idsArgument = ids.isEmpty ? '' : 'ids: {$entries},';
  final throws = ids.isEmpty
      ? ''
      : '''
  ///
  /// Throws an [ArgumentError] when an id cannot be the id of a document.
''';
  return '''
/// The collection of [$name].
final class ${name}Collection extends $parent<$name, ${name}Fields> {
  /// Creates the collection. A [cache] keeps single documents in memory.
$throws  ${name}Collection(super.fire, {${[...required, 'super.cache'].join(', ')}})
    : super(
        path: ${dartString(path.template)},$idsArgument
        fields: const ${name}Fields(),
        fromDoc: _\$${name}FromDoc,
        toMap: _\$${name}ToMap,$times
      );
}

/// The accessor of [${name}Collection].
extension ${name}WonzyFire on WonzyFire {
  /// The collection of [$name], without a cache in memory.
$throws  ${name}Collection ${_accessor(accessor, '${name}Collection', ids, required)}
}''';
}

String _accessor(
  String accessor,
  String className,
  List<String> ids,
  List<String> parameters,
) {
  if (ids.isEmpty) return 'get $accessor => $className(this);';
  final arguments = ids.map((id) => '$id: $id').join(', ');
  return '$accessor({${parameters.join(', ')}}) => '
      '$className(this, $arguments);';
}
