# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.1.0-dev (Unreleased)

### Added

- Functions that turn a class with `@FireCollection` or `@FireModel` into what Firestore
  stores, and back. A document that does not fit fails with the name of the field.
- A build error for every class that cannot be stored, with the field and what to change.
