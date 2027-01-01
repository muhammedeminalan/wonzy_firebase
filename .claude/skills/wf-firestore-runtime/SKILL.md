---
name: wf-firestore-runtime
description: Semantics and pitfalls of the Firestore runtime (timeouts, offline writes, soft delete, paging, cache, transactions). Use when working in lib/src/firestore or lib/src/core.
paths:
  - "packages/wonzy_firebase/lib/src/firestore/**"
  - "packages/wonzy_firebase/lib/src/core/**"
---

# Firestore runtime

The contract is the table in `docs/design.md` §4.1. Code that disagrees with it is wrong,
or the table needs an ADR.

## Pitfalls

| Pitfall | Rule |
|---|---|
| A write future never completes offline | Bound the wait, return `queued`, keep the future in `settled` |
| A late rejection of a queued write | Route it to `settled`; it must never be an unhandled async error |
| Retrying a timed-out write | Never. It writes twice |
| An empty cache after a timeout | Not an empty result: return `timeout` |
| A next page served from the cache | Never: it looks like the end of the list |
| `exists == false` and `isFromCache` | Unknown, not missing: `unavailable` |
| `serverTimestamp` in a pending snapshot | `null` by default; use the SDK estimate option |
| A transaction body runs more than once | It must have no side effects outside `tx`; document it |
| `Future.timeout` | Stops waiting, does not cancel the operation |
| Collecting results with `whereType` or `try/catch continue` | Hides broken documents. Fail the list with the path |
| `whereIn` and `arrayContainsAny` | At most 30 values. An empty list is an error, not "everything" |
| Ids from routes or QR codes | May contain `/` or be empty. Validate before building a path |
| Dots in map keys | Use `FieldPath`, not a dotted string |
| Logging a path | It contains user ids. Log the pattern `clubs/*/posts/*` |

## Performance
- Fewer documents beats faster code: limits, aggregates, the cache.
- Firestore calls stay on the root isolate. Only plain Dart values may cross to another
  one, never snapshots, `Timestamp`, `GeoPoint` or `DocumentReference`.
- Use an isolate only after measuring: small lists get slower.
- No claim about speed without a benchmark in the repository.

## Porting from `gu_data`
Read the source and its test, list the app-specific parts, port the test first in English,
then the code. The "Change while porting" column in `docs/references.md` is mandatory.
