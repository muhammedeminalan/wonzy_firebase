# 0005 — PRs merge with a merge commit

**Status:** Accepted (owner, 2027-01-01)

**Context.** The owner wants small, separate commits to stay visible in the history.

**Decision.** Merge commits only. Squash and rebase merging are disabled in the repository
settings.

**Consequences.** Every commit in a PR must build and make sense on its own.
