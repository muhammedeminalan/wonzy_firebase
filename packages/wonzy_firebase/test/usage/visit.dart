import 'package:wonzy_firebase/firestore.dart';

/// A class without annotations, for a collection that is written by hand.
final class Visit {
  const Visit({required this.place, this.id = '', this.at});

  Visit.fromDoc(FireDoc doc)
    : id = doc.id,
      place = doc.data['place']! as String,
      at = doc.data['at'] as DateTime?;

  final String id;
  final String place;
  final DateTime? at;

  Map<String, Object?> toMap() => {'place': place, 'at': at};
}
