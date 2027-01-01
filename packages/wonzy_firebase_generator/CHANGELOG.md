# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

0.8.0 is the first version on pub.dev. The ones below it were steps in the repository.

## 1.0.0 (2027-01-02)

Generates for `wonzy_firebase` 1.0.0. Nothing else changed.

## 0.8.1 (2027-01-02)

### Added

- The documentation in Turkish: `README.tr.md`, and a short part in the README. The code is the
  same as in 0.8.0.

## 0.8.0 (2027-01-01)

### Added

- `@FireCollection(times:)`, also for the lists of the `rules` command.

## 0.7.0 (not published)

### Changed

- Goes with `wonzy_firebase` 0.7.0. Nothing else has changed.

## 0.6.0 (not published)

### Changed

- Goes with `wonzy_firebase` 0.6.0. Nothing else has changed.

## 0.5.0 (not published)

### Changed

- Goes with `wonzy_firebase` 0.5.0. Nothing else has changed.

## 0.4.0 (not published)

### Added

- `dart run wonzy_firebase_generator:rules --file=firestore.rules` writes the fields of every
  collection into marked blocks of your Security Rules. Nothing else in the file changes.
- The same command with `--check` changes nothing, prints the difference and exits with 1 when a
  block does not fit the models, for CI.
- Names that `MetaFields` changes in `lib/` are compared with `--meta-field`, and one that is not
  passed is an error.

## 0.3.0 (not published)

### Added

- `@Min`, `@Max`, `@MaxLength` and `@NotEmpty` on a field. A write that breaks one sends
  nothing and fails with `FirestoreErrorCode.invalidArgument`, and the message names the field
  but not the value. This helps the user of an app. Only Security Rules protect the data.

## 0.2.0 (not published)

### Added

- Functions that turn a class with `@FireCollection` or `@FireModel` into what Firestore
  stores, and back. A document that does not fit fails with the name of the field.
- A build error for every class that cannot be stored, with the field and what to change. This
  includes a union of `freezed`, a private class, a class next to another one with the name of
  generated code, and a `createdAt` that is no `DateTime`.
- A class such as `ClubFields` with a getter for every stored field. A filter with a value of
  the wrong type does not compile, and `c.address.city` is the field `city` in the map
  `address`.
- The same fields make typed changes: `c.memberCount.increment(1)`,
  `c.tags.arrayUnion(['new'])`, `c.address.city.set('Ankara')`. Only numbers can be
  incremented, and only lists have items.
- A collection class and an accessor for every model with `@FireCollection`: `fire.clubs`, and
  `fire.clubPosts(clubId: id)` for a subcollection. Two collections of one library with the
  same accessor are a build error.

