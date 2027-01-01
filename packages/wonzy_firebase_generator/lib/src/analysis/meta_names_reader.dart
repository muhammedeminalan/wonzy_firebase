import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:wonzy_firebase_generator/src/analysis/annotation_reader.dart';

/// A name that `MetaFields(...)` gives to one of the fields that the package
/// writes by itself.
///
/// `parameter` is the one of `MetaFields`, such as `createdAt`, and `name` is
/// `null` when the code passes something that is not constant. `place` is where
/// that happens.
typedef MetaName = ({String parameter, String? name, String place});

/// Whether [unit] has a call that [metaNamesIn] could find something in.
///
/// It needs no resolved types, which take much longer.
bool mayHaveMetaNames(CompilationUnit unit) => _callsIn(unit).isNotEmpty;

/// The names in [file], however the code creates the `MetaFields`: with their
/// name, with `.new(...)`, through a typedef or with a function for it.
List<MetaName> metaNamesIn(ResolvedUnitResult file) => [
  for (final call in _callsIn(file.unit))
    if (_createsMetaFields(call.parent))
      for (final argument in call.arguments)
        (
          parameter: argument.beginToken.lexeme,
          name: _constantOf(argument.childEntities.last),
          place: '${file.uri}:${file.lineInfo.getLocation(argument.offset)}',
        ),
];

bool _createsMetaFields(AstNode? call) {
  final type = call is Expression ? call.staticType?.element : null;
  return type != null &&
      type.name == 'MetaFields' &&
      isInPackage(type, const {'wonzy_firebase'});
}

String? _constantOf(Object value) => value is Expression
    ? value.computeConstantValue()?.value?.toStringValue()
    : null;

List<ArgumentList> _callsIn(CompilationUnit unit) {
  final visitor = _CallVisitor();
  unit.accept(visitor);
  return visitor.calls;
}

/// Finds the calls that pass nothing but parameters of `MetaFields`.
final class _CallVisitor extends RecursiveAstVisitor<void> {
  final calls = <ArgumentList>[];

  @override
  void visitArgumentList(ArgumentList node) {
    if (node.arguments.isNotEmpty && node.arguments.every(_isOfMetaFields)) {
      calls.add(node);
    }
    super.visitArgumentList(node);
  }

  /// A named argument is not the same class in every version of the analyzer.
  bool _isOfMetaFields(AstNode argument) =>
      _parameters.contains(argument.beginToken.lexeme) &&
      argument.beginToken.next?.lexeme == ':';
}

const _parameters = {
  'createdAt',
  'updatedAt',
  'isDeleted',
  'deletedAt',
  'deletedBy',
};
