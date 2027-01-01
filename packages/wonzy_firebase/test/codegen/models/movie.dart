import 'package:wonzy_firebase/wonzy_firebase.dart';

import 'movie_collection.dart' as c;

part 'movie.g.dart';

/// Has two factories for its own constructors.
@FireCollection('movies')
class Movie {
  const factory Movie({
    required String id,
    required String title,
    Role? lead,
    c.MovieCollection? partOf,
  }) = Movie._;
  const factory Movie.untitled({required String id}) = Movie._untitled;

  const Movie._({
    required this.id,
    required this.title,
    this.lead,
    this.partOf,
  });
  const Movie._untitled({required this.id})
    : title = 'Untitled',
      lead = null,
      partOf = null;

  final String id;
  final String title;
  final Role? lead;
  final c.MovieCollection? partOf;
}

/// Has two factories for the constructors of one other class.
@FireModel()
abstract class Role {
  const factory Role(String name, {int? salary}) = _Role;
  const factory Role.extra() = _Role.extra;

  String get name;
  int? get salary;
}

class _Role implements Role {
  const _Role(this.name, {this.salary});
  const _Role.extra() : name = 'Extra', salary = 1;

  @override
  final String name;
  @override
  final int? salary;
}
