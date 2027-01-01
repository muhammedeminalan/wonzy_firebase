# Architecture decisions

One file per decision: `NNNN-short-title.md`. An accepted ADR is binding. To change it,
add a new ADR that supersedes it and get the owner's approval in the PR.

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-one-package-several-entry-points.md) | One runtime package with several entry points | Accepted |
| [0002](0002-result-instead-of-exceptions.md) | Expected failures are values | Accepted |
| [0003](0003-generator-is-a-separate-package.md) | The generator is a separate package without a runtime dependency | Accepted |
| [0004](0004-queued-writes-are-not-errors.md) | A timed-out write is queued, not failed | Accepted |
| [0005](0005-merge-commits-not-squash.md) | PRs merge with a merge commit | Accepted |
| [0006](0006-companion-packages.md) | Products with native side effects are companion packages | Accepted for now |
