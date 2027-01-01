import 'package:test/test.dart';
import 'package:wonzy_firebase_generator/src/emitters/rule_emitter.dart';

import '../support/analysis.dart';

void main() {
  Future<String> rulesOfA(String type) async {
    final specs = await specsOf('''
@FireModel()
class Club { const Club(this.a); final $type a; }
@FireModel()
class Place { const Place(this.city); @NotEmpty() final String city; }
@FireModel()
class Plain { const Plain(this.city); final String city; }
''');
    return emitModelRules(specs.first);
  }

  for (final type in ['List<Place>', 'Set<Place?>', 'Map<String, Place>']) {
    test('the rules of the models in a $type', () async {
      expect(
        await rulesOfA(type),
        "const {'a': FieldRules(items: "
        'FieldRules(fields: PlaceFireModel.fireRules))}',
      );
    });
  }

  test('a model without limits has none', () async {
    expect(await rulesOfA('Set<Plain>'), 'const {}');
  });
}
