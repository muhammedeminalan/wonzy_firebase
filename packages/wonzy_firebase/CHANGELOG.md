# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.1.0-dev (Unreleased)

### Added

- `FireResult`, a typed success or failure, and `FireError`, what every failure tells.
- `FirestoreError` with a `FirestoreErrorCode` to switch on, and `TransactionAbort`.
- `FireConfig`, `MetaFields`, `RetryPolicy` and `PageProbe`: the settings.
- `WriteReceipt`: tells a confirmed write from a queued one, and reports a late rejection.
