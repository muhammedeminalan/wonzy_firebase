import 'package:wonzy_firebase/wonzy_firebase.dart';

part 'movie_collection.g.dart';

/// Has the name of the class that is generated for `Movie`.
@FireModel()
class MovieCollection {
  const MovieCollection(this.title);

  final String title;
}
