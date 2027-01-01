# 0004 — A timed-out write is queued, not failed

**Status:** Accepted

**Context.** Offline, the SDK applies a write locally, queues it and completes the future
only when the server confirms. Treating a timeout as an error makes callers retry, which
writes twice. `gu_data` returns plain success, which hides that the server has not
confirmed yet and loses a later rejection.

**Decision.** A write returns `WriteReceipt`. Its `status` is `confirmed` or `queued`, and
`settled` completes with the final outcome. Transactions are different: they need the
server, so a timeout there is a failure.

**Consequences.** `settled` may stay pending for as long as the device is offline, and a
queued write can outlive the process, in which case nobody observes it. Document both.
