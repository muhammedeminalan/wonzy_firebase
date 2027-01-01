import 'package:wonzy_firebase/wonzy_firebase.dart';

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
