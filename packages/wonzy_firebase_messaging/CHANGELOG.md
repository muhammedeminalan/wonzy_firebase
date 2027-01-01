# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.2.0 (Unreleased)

### Changed

- The package depends on `wonzy_firebase_core` 1.0.0.

## 0.1.0 (2027-01-01)

### Added

- `WonzyMessaging` with the permission, the token, topics, opened messages and messages in the
  foreground. Every call returns a `MessagingResult`.
- `watchOpened`, one stream with the message that started the app and every later one that
  somebody opened, each once while the app runs, also for a late listener.
- `MessagingPermission`, a state that says whether the system can still ask.
- `FireMessage` with a payload that the app decodes, and `MessagingError` with a code.
- Guides for badges, images and the background handler.
