---
name: wf-testing
description: How tests are written and what counts as proof in this repository. Use when writing, reviewing or fixing tests, or when coverage drops.
---

# Tests

## Order
Failing test, smallest code, green, commit. A test that never failed proves nothing.

## Choose the layer
| To prove | Use |
|---|---|
| Error mapping, timeout, retry, cache | Hand-written stubs and a controlled clock |
| Queries and payloads | `fake_cloud_firestore` |
| Real types, indexes, Rules, limits | Firestore emulator |
| Generator output | `build_test` |

`fake_cloud_firestore` does not enforce Rules or limits and has incomplete support for some
cursors. Never use it as the only proof of offline, timeout or permission behaviour.

## Rules
- Names state behaviour: `returns queued when the server does not answer in time`.
- One behaviour per test. Assert the whole result, including `code`, not only `isSuccess`.
- No real delays, network, randomness or current time. Use `fake_async` or the injected clock.
- Stubs are hand-written, in `test/support/`, and reproduce documented SDK behaviour. Link the source.
- Cover borders: empty, one, limit, limit + 1, cancelled, called twice.
- No `skip`, no commented-out tests. A flaky test is a bug: find the race.
- Coverage of `lib/` stays at or above 90 %. Coverage without assertions does not count.

## Bug fixes
First commit: a test that reproduces the bug. Second commit: the fix.
