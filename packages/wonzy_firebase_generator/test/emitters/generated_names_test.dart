import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/specs.dart';

import '../support/generated.dart';
import '../support/sources.dart';

/// Every kind of value, in both kinds of models.
final String _library = clubLibrary('''
enum Color { red }
@FireModel()
class Place {
  const Place(this.color, {this.near, this.visits = const {}});
  final Color? color;
  final Place? near;
  final Map<String, Color?> visits;
}
@FireCollection('clubs', softDelete: true)
class Club {
  const Club(this.id, this.color, this.places, this.colors, this.tags);
  final String id;
  final Color color;
  final List<Place> places;
  final Map<String, Set<Color>> colors;
  final List<String> tags;
}
@FireCollection('clubs/{clubId}/posts', times: FireTimes.created)
class Post {
  const Post(this.place, this.text);
  final Place place;
  @NotEmpty()
  final String text;
}
''');

/// The names that code uses from the top of other libraries.
final class _UsedNames extends RecursiveAstVisitor<void> {
  final core = <String>{};
  final runtime = <String>{};

  void _add(Element? element) {
    final library = element?.library;
    if (library == null || !library.children.contains(element)) return;
    if (library.isDartCore) core.add(element!.displayName);
    if (library.uri.toString().startsWith('package:wonzy_firebase/')) {
      runtime.add(element!.displayName);
    }
  }

  // A name in a comment is no code.
  @override
  void visitComment(Comment node) {}

  @override
  void visitNamedType(NamedType node) {
    _add(node.element);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    _add(node.element);
    super.visitSimpleIdentifier(node);
  }
}

// The generator rejects a model when one of these names is taken, or means
// something else. So the lists must not fall behind the output.
void main() {
  late Set<String> declared;
  final used = _UsedNames();

  setUpAll(() async {
    final outputs = await generate({clubPath: _library});
    await resolveSources({clubPath: _library, ...outputs, ...runtimeSources}, (
      resolver,
    ) async {
      final library = await resolver.libraryFor(AssetId.parse(clubPath));
      declared = {for (final element in library.children) element.displayName};
      final result = await library.session.getResolvedLibraryByElement(library);
      final units = (result as ResolvedLibraryResult).units;
      units.singleWhere((unit) => unit.isPart).unit.accept(used);
    });
  });

  test('the names that are generated', () {
    expect(declared.difference({'Color', 'Place', 'Club', 'Post'}), {
      ...generatedNamesOf('Place', isCollection: false),
      ...generatedNamesOf('Club', isCollection: true),
      ...generatedNamesOf('Post', isCollection: true),
    });
  });

  test('the names of other libraries', () {
    expect(used.runtime, {...runtimeNames, ...ruleNames, ...timesNames});
    // The types of fields, which are checked where they are read.
    expect(used.core.difference({'List', 'Set'}), coreNames);
  });
}
