import 'package:wonzy_firebase_generator/src/analysis/meta_names_reader.dart';
import 'package:wonzy_firebase_generator/src/rules/written_fields.dart';

/// Compares the names on the command line with those in the code.
final class MetaNames {
  MetaNames._(this.wrong, this.unconfirmed);

  /// Compares [passed] with the names that were [found] in the package.
  factory MetaNames.compare(
    List<MetaName> found,
    Map<MetaField, String> passed,
  ) {
    final wrong = <MetaName>[];
    final unconfirmed = <MetaField>[];
    for (final field in MetaField.values) {
      final names = found.where((found) => found.parameter == field.name);
      final name = passed[field];
      if (name == null) {
        wrong.addAll(names.where((found) => found.name != field.name));
      } else if (names.every((found) => found.name != name)) {
        // The usual name needs no `MetaFields`, so they never confirm it.
        if (name == field.name || names.every((found) => found.name == null)) {
          unconfirmed.add(field);
        } else {
          wrong.addAll(names);
        }
      }
    }
    return MetaNames._(wrong, unconfirmed);
  }

  /// The names in the code that the command line does not have.
  final List<MetaName> wrong;

  /// What the command line renames without a constant in the code that says the
  /// same.
  final List<MetaField> unconfirmed;
}
