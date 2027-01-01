---
name: wf-git-flow
description: Branch, commit, PR and merge rules. Use before creating a branch, committing, opening or merging a PR.
---

# Git flow

## Branches
`<type>/wf-<nn>-<slug>` from an up-to-date `main`, for example `feat/wf-16-soft-delete`.
Work outside the roadmap: `fix/<issue>-<slug>`.
Types: `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `build`, `ci`, `chore`, `style`.

## Commits
```
<type>(<scope>): <imperative, lower case, no final period, max 72 characters>

Why this change is needed, when the title does not say it.

Refs #12
```
- **English only.** Scopes: `core`, `firestore`, `auth`, `storage`, `functions`, `config`, `messaging`, `analytics`, `database`, `generator`, `testing`, `example`, `deps`, `release`, or none.
- **Few commits, each a whole change with its tests and docs.** One to five for a task. Before the
  first push, combine small ones: `git reset --soft <base>`, then commit again by topic.
- Every commit compiles and passes its tests: merge commits keep them all in history.
- Stage by path (`git add <file>`), then read `git diff --staged` before committing.
- Generated or moved files, and formatting of code you did not change, get a commit of their own.
- Breaking: `feat(firestore)!: ...` with a `BREAKING CHANGE:` footer.

Good sequence:
```
feat(firestore): add soft delete and restore
feat(generator): generate the filter for deleted documents
```
Bad: `update files`, `WIP`, `fix typo`, `test: add one more case`,
`feat: soft delete, pagination and fixes`.

Hooks in `.githooks/` enforce the format, English and size. If the size limit stops you,
split the commit. `WONZY_LARGE_COMMIT=1` is only for generated or moved files; say why in the body.

## Pull requests
- Title in the same format as a commit. Body from the template, with `Closes #<issue>`.
- One task each. Above about 600 changed lines without generated files, split it.
- Open as a draft when checks are not expected to pass yet.
- Merge only with every check green: `gh pr merge --merge --delete-branch`.
- Fixes after review are new commits, not amended ones.

## Recovering
- Committed on the wrong branch, not pushed: create the right branch there, then ask the
  owner before moving the other one.
- Conflict with `main`: merge `main` into the branch. No rebase after pushing.
- A merged change is broken: open a `git revert` PR first, then fix.
