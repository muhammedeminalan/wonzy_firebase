// One lint below only looks at versions such as 0.8.0 and 1.0.0, so its ignores
// are not needed in a patch.
// ignore_for_file: unnecessary_ignore

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'place.dart' as p;

part 'everything.g.dart';

enum Color { red, green }

/// Hides the name of the value too, and the extension of Dart that has it.
extension EnumName on Color {
  String get name => '$index';
}

enum City {
  ankara('Ankara'),
  izmir('Izmir');

  const City(this.name);

  /// Hides the name of the value, which is what has to be stored.
  final String name;
}

/// Every supported type.
@FireModel()
class Everything {
  const Everything({
    required this.text,
    required this.count,
    required this.ratio,
    required this.amount,
    required this.isOpen,
    required this.time,
    required this.point,
    required this.bytes,
    required this.reference,
    required this.color,
    required this.city,
    required this.place,
    required this.texts,
    required this.numbers,
    required this.scores,
    required this.colors,
    required this.cities,
    required this.palette,
    required this.places,
    required this.deep,
  });

  final String text;
  final int count;
  final double ratio;
  final num amount;
  final bool isOpen;
  final DateTime time;
  final GeoPoint point;
  final Blob bytes;
  final DocumentReference<Map<String, dynamic>> reference;
  final Color color;
  final City city;
  final p.Place place;
  final List<String> texts;
  final Set<int> numbers;
  final Map<String, double> scores;
  final List<Color> colors;
  final Set<City> cities;
  final Map<String, Color> palette;
  final List<p.Place> places;
  final Map<String, List<Map<String, Set<DateTime?>>?>> deep;
}

/// The nullable form of every supported type.
@FireModel()
class Nothing {
  const Nothing({
    this.text,
    this.count,
    this.ratio,
    this.amount,
    this.isOpen,
    this.time,
    this.point,
    this.bytes,
    this.reference,
    this.color,
    this.city,
    this.place,
    this.texts,
    this.numbers,
    this.scores,
    this.colors,
    this.cities,
    this.palette,
    this.places,
  });

  final String? text;
  final int? count;
  final double? ratio;
  final num? amount;
  final bool? isOpen;
  final DateTime? time;
  final GeoPoint? point;
  final Blob? bytes;
  final DocumentReference<Map<String, dynamic>>? reference;
  final Color? color;
  final City? city;
  final p.Place? place;
  final List<String?>? texts;
  final Set<int?>? numbers;
  final Map<String, double?>? scores;
  final List<Color?>? colors;
  final Set<City?>? cities;
  final Map<String, Color?>? palette;
  final List<p.Place?>? places;
}

/// Names and default values that need care.
@FireModel()
class Oddities {
  const Oddities(
    this.pattern,
    this.price, [
    this.cache = 0,
    this.level = lowest,
    this.tags = const ['new'],
    this.limit = 3,
  ]) : total = price ?? 0;

  static const lowest = 1;

  @FireField(ignore: true)
  final RegExp? pattern;
  @FireField(name: r'price.in-$')
  final int? price;
  @FireField(ignore: true)
  final int cache;
  final int level;
  @FireField(name: "the owner's")
  final List<String> tags;
  final int? limit;
  @FireField(ignore: true)
  final int total;
}

/// A field that only old documents have.
@FireModel()
class Renamed {
  const Renamed({
    this.name,
    // Nothing else reads it from old documents.
    // ignore: remove_deprecations_in_breaking_versions
    @Deprecated('Use name.') this.title,
  });

  final String? name;
  // See the constructor.
  // ignore: remove_deprecations_in_breaking_versions
  @Deprecated('Use name.')
  final String? title;
}
