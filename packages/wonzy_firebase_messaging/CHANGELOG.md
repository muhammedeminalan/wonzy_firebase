# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 1.0.0 (2027-01-02)

The API is stable: a breaking change needs version 2.0.0. The code is the same as in 0.2.0.

`MessagingPermission` says that a minor version can add values, and the examples end their `switch`
with `_`.

## 0.2.0 (2027-01-02)

### Changed

- The package depends on `wonzy_firebase_core` 1.0.0.

## 0.1.1 (2027-01-02)

### Added

- The documentation in Turkish: `README.tr.md`, a Turkish version of both guides in `doc/`, and a
  short part in the README. The code is the same as in 0.1.0.
- The README has every call, setting, permission state and error code, with what a message
  contains.

## 0.1.0 (2027-01-01)

### Added

- `WonzyMessaging` with the permission, the token, topics, opened messages and messages in the
  foreground. Every call returns a `MessagingResult`.
- `watchOpened`, one stream with the message that started the app and every later one that
  somebody opened, each once while the app runs, also for a late listener.
- `MessagingPermission`, a state that says whether the system can still ask.
- `FireMessage` with a payload that the app decodes, and `MessagingError` with a code.
- Guides for badges, images and the background handler.
