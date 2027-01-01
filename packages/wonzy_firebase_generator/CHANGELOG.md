# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.1.0-dev (Unreleased)

### Added

- Functions that turn a class with `@FireCollection` or `@FireModel` into what Firestore
  stores, and back. A document that does not fit fails with the name of the field.
- A build error for every class that cannot be stored, with the field and what to change.
- A class such as `ClubFields` with a getter for every stored field. A filter with a value of
  the wrong type does not compile, and `c.address.city` is the field `city` in the map
  `address`.
- The same fields make typed changes: `c.memberCount.increment(1)`,
  `c.tags.arrayUnion(['new'])`, `c.address.city.set('Ankara')`. Only numbers can be
  incremented, and only lists have items.
- A collection class and an accessor for every model with `@FireCollection`: `fire.clubs`, and
  `fire.clubPosts(clubId: id)` for a subcollection. Two collections of one library with the
  same accessor are a build error.
- `dart run wonzy_firebase_generator:rules --file=firestore.rules` writes the fields of every
  collection into marked blocks of your Security Rules. Nothing else in the file changes.
- The same command with `--check` changes nothing, prints the difference and exits with 1 when a
  block does not fit the models, for CI.
- Names that `MetaFields` changes in `lib/` are compared with `--meta-field`, and one that is not
  passed is an error.
