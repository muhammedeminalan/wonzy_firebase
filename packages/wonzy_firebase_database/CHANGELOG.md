# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 1.0.0 (2027-01-02)

The API is stable: a breaking change needs version 2.0.0. The code is the same as in 0.2.0.

`DatabaseErrorCode` says that a minor version can add values.

## 0.2.0 (2027-01-02)

### Changed

- The package depends on `wonzy_firebase_core` 1.0.0.

## 0.1.1 (2027-01-02)

### Added

- The documentation in Turkish: `README.tr.md`, and a short part in the README. The code is the
  same as in 0.1.0.
- The README has every call, query parameter and setting, with what it returns.

## 0.1.0 (2027-01-01)

### Added

- `DatabaseListRef` and `DatabaseValueRef`, typed references to a list of children and to one
  value. A child that does not fit the model is a failure with its path.
- `get`, `set`, `update`, `remove`, `push` and `runTransaction`, and `WonzyDatabase.update` for
  several places at once. Each returns a `DatabaseResult` with a code for every error of the SDK.
- `DatabaseReceipt` tells a write that the server has confirmed from one that is queued, and says
  later how a queued one ended.
- `watch` and `watchList`, streams with errors as events.
- `orderByChild`, `orderByKey` and `orderByValue` with bounds and limits, and `getPage` with pages
  in both directions that neither lose nor repeat children with equal values.
- `setOnDisconnect`, `removeOnDisconnect`, `cancelOnDisconnect` and `watchConnection` for presence.
- A read without a network is `unavailable` on every platform, where the SDK of Apple platforms
  says "permission denied" and the web waits for ever.
- Fields, values and queries that the SDK would stop the app for are failures, and nothing is sent.
  `isDatabaseKey` checks a key that comes from outside of the app.
- A number without decimals is an `int` on every platform.
