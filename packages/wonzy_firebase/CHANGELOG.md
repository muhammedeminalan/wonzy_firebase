# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## 0.1.0-dev (Unreleased)

### Added

- `FireResult`, a typed success or failure, and `FireError`, what every failure tells.
- `FirestoreError` with a `FirestoreErrorCode` to switch on, and `TransactionAbort`.
- `FireConfig`, `MetaFields`, `RetryPolicy` and `PageProbe`: the settings.
- `WriteReceipt`: tells a confirmed write from a queued one, and reports a late rejection.
- `FireDoc`: a document with UTC times, and reads that tell a missing document from an unknown one.
- `AddReceipt`: the id of a new document, also while the write is queued.
- Soft delete: who and when are written, a restore keeps the keys, and a physical delete is called `hardDelete`.
- `PageResult` and `PageCursor`: pages that keep documents with equal sort values apart, and know whether another one follows and whether they come from the local cache.
- Streams of documents and lists: errors are events, estimated server times, and an offline device that later learns that a list is really empty.
- Batches of up to 500 writes, and transactions that read before they write and can be stopped with a reason.
