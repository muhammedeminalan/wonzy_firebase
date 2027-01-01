import 'package:meta/meta.dart';
import 'package:meta/meta_meta.dart';
import 'package:wonzy_firebase/src/core/fire_times.dart';

/// Generates the code that reads and writes the documents of a collection.
///
/// Every field needs a constructor parameter with the same name. A `String`
/// named `id` holds the document id; use [FireId] for another name.
///
/// ```dart
/// import 'package:wonzy_firebase/wonzy_firebase.dart';
///
/// part 'club.g.dart';
///
/// @FireCollection('clubs', softDelete: true)
/// class Club {
///   const Club({required this.id, required this.name, this.memberCount = 0});
///
///   final String id;
///   final String name;
///   final int memberCount;
/// }
/// ```
///
/// Then run `dart run build_runner build`. A model that cannot be generated is
/// a build error that names the field. An annotation does nothing at run time.
///
/// A field can be a `String`, `int`, `double`, `num`, `bool`, [DateTime], an
/// enum, a `GeoPoint`, `Blob` or `DocumentReference`, a class with
/// [FireModel], and a `List`, `Set` or `Map<String, ...>` of these. Each of
/// them may be nullable. Enums are stored by the name of the value.
///
/// Reading a document fails when a field is missing or has another type. A
/// missing field is fine when its parameter has a default value or accepts
/// `null`, so give a new field one of both while old documents exist.
///
/// Firestore stores a [DateTime] as a moment, without its time zone, and it is
/// read in UTC. A local time is therefore not `==` to what comes back: compare
/// with [DateTime.isAtSameMomentAs], or show it with [DateTime.toLocal].
///
/// The package sets the fields of `MetaFields` itself. A field with such a name
/// is read but never written: `createdAt` and `updatedAt` as [times] says,
/// `isDeleted`, `deletedAt` and `deletedBy` only with [softDelete]. Otherwise
/// they are fields like any other. Declare the times nullable, because a fresh
/// document has no server time yet. Another type, such as an `int createdAt`,
/// is a build error, also when `FireConfig` gives the field of the package
/// another name: the generator does not know that.
///
/// The names `ClubFields`, `ClubCollection` and `ClubWonzyFire` are generated
/// for a class `Club`, so nothing else in its library can have them.
@immutable
@Target({TargetKind.classType})
final class FireCollection {
  /// Describes a collection.
  const FireCollection(
    this.path, {
    this.softDelete = false,
    this.accessor,
    this.times = FireTimes.both,
  });

  /// Where the documents are, such as `clubs`.
  ///
  /// The path of a subcollection names the ids of its parents:
  /// `clubs/{clubId}/posts`. They become required parameters.
  final String path;

  /// Whether documents are marked as deleted instead of removed.
  ///
  /// Queries then leave out deleted documents, unless they ask for them.
  final bool softDelete;

  /// The name of the getter or method that returns the collection.
  ///
  /// When it is `null`, it comes from the last part of [path]: `fire.clubs` for
  /// `clubs`, and `fire.clubMembers` for `club-members`. Set it when two
  /// collections would get the same name:
  ///
  /// ```dart
  /// @FireCollection('clubs/{clubId}/posts', accessor: 'clubPosts')
  /// ```
  ///
  /// This one is called with the ids: `fire.clubPosts(clubId: id)`.
  ///
  /// The same name twice in one library, or the name of a member of
  /// `WonzyFire`, is a build error. The generator does not see that two
  /// libraries have the same name. Dart reports it as an ambiguous extension
  /// member where both are imported and the name is used.
  final String? accessor;

  /// Which times the package writes into every document.
  ///
  /// ```dart
  /// @FireCollection('log', times: FireTimes.created)
  /// ```
  final FireTimes times;
}

/// Generates the code that reads and writes a map inside a document.
///
/// Use the class as the type of a field, alone or in a `List`, `Set` or `Map`:
///
/// ```dart
/// @FireModel()
/// class Address {
///   const Address({required this.city, this.street});
///
///   final String city;
///   final String? street;
/// }
/// ```
///
/// A map has no document id, so a field named `id` is stored like any other.
///
/// The extension `AddressFireModel` and the class `AddressFieldRef` are
/// generated next to the class. A library that uses the class as the type of a
/// field needs all of them, so do not hide them with `show` when you import or
/// export the class.
@immutable
@Target({TargetKind.classType})
final class FireModel {
  /// Describes a map.
  const FireModel();
}

/// Marks the `String` that holds the document id.
///
/// Needed only when the field is not named `id`:
///
/// ```dart
/// @FireId()
/// final String slug;
/// ```
///
/// The id is read from the document and never stored as a field of it. Filters
/// and sort orders call it `documentId`, whatever the name of the field is.
@immutable
@Target({TargetKind.field, TargetKind.parameter})
final class FireId {
  /// Marks the document id.
  const FireId();
}

/// Changes how one field is stored.
///
/// ```dart
/// @FireField(name: 'member_count')
/// final int memberCount;
///
/// @FireField(ignore: true)
/// final RegExp? pattern;
/// ```
@immutable
@Target({TargetKind.field, TargetKind.parameter})
final class FireField {
  /// Describes a field.
  const FireField({this.name, this.ignore = false});

  /// The name of the field in the document. `null` keeps the name in Dart.
  ///
  /// It is one name, also with a dot in it. It is needed for a name that the
  /// generated fields cannot have, such as `set` in a class with [FireModel].
  final String? name;

  /// Whether the field is neither read nor written.
  ///
  /// The constructor must be able to leave it out: it needs a default value or
  /// a type that can be `null`. Anything else is a build error.
  final bool ignore;
}

/// The smallest number that a field may get. [value] itself is allowed.
///
/// ```dart
/// @Min(1)
/// @Max(5)
/// final int stars;
///
/// @NotEmpty()
/// @MaxLength(40)
/// final String name;
/// ```
///
/// Like [Max], [MaxLength] and [NotEmpty] it is a rule for writes. A write that
/// breaks it sends nothing and fails with `FirestoreErrorCode.invalidArgument`.
/// The message names the field and the limit, but never the value.
///
/// This helps the user of your app, who gets an answer at once and offline. It
/// does not protect the data: anybody can write to Firestore without your app.
/// Only Security Rules do that, so repeat every rule there.
///
/// Check the input in your form too. A write that gets here with a wrong value
/// counts as a bug, and `FireConfig.onUnexpectedError` hears of it.
///
/// Checked are:
///
/// - a whole document, with every model in it, also in lists and maps
/// - the new value of a field in an update: `c.stars.set(3)`
/// - the models that `arrayUnion` adds to a list
///
/// Not checked are changes whose result only the server knows: a number after
/// `increment`, and the length of a list after `arrayUnion` or `arrayRemove`.
///
/// `null` breaks no rule. Neither do reads and filters: a document that is
/// older than a rule can still be read and found. Changing its other fields
/// with an update works too, but writing it as a whole fails until the value is
/// right.
@immutable
@Target({TargetKind.field, TargetKind.parameter})
final class Min {
  /// Allows [value] and everything above it, for an `int`, `double` or `num`.
  const Min(this.value);

  /// The smallest number that is allowed.
  final num value;
}

/// The largest number that a field may get. [value] itself is allowed.
///
/// See [Min] for when it is checked.
@immutable
@Target({TargetKind.field, TargetKind.parameter})
final class Max {
  /// Allows [value] and everything below it, for an `int`, `double` or `num`.
  const Max(this.value);

  /// The largest number that is allowed.
  final num value;
}

/// The largest length of a `String`, a `List`, a `Set` or a `Map`.
///
/// The length of a text is its [String.length], which counts UTF-16 code units:
/// an emoji has two or more. `size()` counted the same in Security Rules when
/// this was tried with the Firestore emulator. The reference of the rules only
/// says "characters".
///
/// On a list it limits the number of items, not the length of each.
///
/// See [Min] for when it is checked.
@immutable
@Target({TargetKind.field, TargetKind.parameter})
final class MaxLength {
  /// Allows a length of up to [value], which is at least 1.
  const MaxLength(this.value);

  /// The largest length that is allowed.
  final int value;
}

/// A `String`, `List`, `Set` or `Map` that may not be empty.
///
/// A text of spaces is not empty. `null` is allowed when the type of the field
/// is nullable.
///
/// See [Min] for when it is checked.
@immutable
@Target({TargetKind.field, TargetKind.parameter})
final class NotEmpty {
  /// Needs at least one character, item or entry.
  const NotEmpty();
}
