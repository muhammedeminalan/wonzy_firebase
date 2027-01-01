import 'package:wonzy_firebase/src/annotations/annotations.dart';
import 'package:wonzy_firebase/src/codegen/codegen_version.dart';
import 'package:wonzy_firebase/src/codegen/field_readers.dart';

part 'place.g.dart';

enum Zone { north, south }

/// A nested model of another library.
@FireModel()
class Place {
  const Place({required this.city, this.zone = Zone.north});

  final String city;
  final Zone zone;

  /// Hides the method that is generated.
  Map<String, Object?> toFireMap() => {'city': city.toUpperCase()};
}
