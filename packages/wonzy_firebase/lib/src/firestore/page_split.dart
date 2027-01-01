import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wonzy_firebase/src/firestore/fire_config.dart';
import 'package:wonzy_firebase/src/firestore/fire_doc.dart';

/// Finds out whether there is more after a page.
extension PageSplit on PageProbe {
  /// How many documents to read for a page of [limit].
  int countFor(int limit) => switch (this) {
    PageProbe.lookahead => limit + 1,
    PageProbe.optimistic => limit,
  };

  /// The documents of the page, without the one that was only read to look
  /// ahead.
  ({List<QueryDocumentSnapshot<Json>> docs, bool hasMore}) split(
    QuerySnapshot<Json> snapshot,
    int limit,
  ) {
    final found = snapshot.docs;
    return (
      docs: found.length > limit ? found.sublist(0, limit) : found,
      hasMore: switch (this) {
        // A short page of the cache does not say that the list ends here.
        _ when snapshot.metadata.isFromCache => found.isNotEmpty,
        PageProbe.lookahead => found.length > limit,
        PageProbe.optimistic => found.length == limit,
      },
    );
  }
}
