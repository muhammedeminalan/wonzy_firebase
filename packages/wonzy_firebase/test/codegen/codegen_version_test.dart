import 'package:flutter_test/flutter_test.dart';
import 'package:wonzy_firebase/src/codegen/codegen_version.dart';

@wonzyCodegenV1
String _generated() => 'code';

void main() {
  test('generated code can name its version as an annotation', () {
    expect(_generated(), 'code');
  });
}
