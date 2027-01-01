---
name: wf-release
description: Prepares and publishes a release to pub.dev through a PR, a tag and GitHub Actions. Run only when the owner types /wf-release.
argument-hint: "<version>"
disable-model-invocation: true
---

# Release `$ARGUMENTS`

Publishing cannot be undone. Every ★ needs an explicit yes from the owner in this conversation.

## 1. Prepare (branch `chore/release-<version>`)
Separate commits:
1. `docs(release): update changelog for <version>` — replace `(Unreleased)` after the version with the date.
2. `chore(release): bump wonzy_firebase to <version>`
3. `chore(release): bump wonzy_firebase_generator to <version>` — from 0.2.0 on.
4. `docs(release): update compatibility table` — when needed.

## 2. Check
- `bash tool/check.sh --release`
- `wf-pub-auditor`, `wf-api-reviewer` and `wf-security-reviewer` on the diff since the last tag.
- Test from outside: a new Flutter app using the packages by path must run the README quick start.
- Read the file list of the dry run. Nothing private, nothing missing.

Open the PR. ★ Show the changelog, scores and breaking changes, and ask to merge.

## 3a. First version of a package: by hand
pub.dev accepts automated publishing only for packages that already exist. The owner logs in
and runs, in the package folder:
```bash
dart pub publish
```
Do not run it for him. Publish the runtime before the generator. Afterwards he opens
`https://pub.dev/packages/<package>/admin` and enables GitHub Actions publishing:

| Field | Value |
|---|---|
| Repository | `muhammedeminalan/wonzy_firebase` |
| Tag pattern | `<package>-v{{version}}` |
| Require environment | `pub.dev` |

Create the `pub.dev` environment on GitHub with the owner as required reviewer, and a tag
rule so only he can push `*-v*` tags.

## 3b. Later versions: by tag
★ Ask, then tag the merge commit on `main`:
```bash
git switch main && git pull --ff-only
git tag -a wonzy_firebase-v<version> -m "wonzy_firebase <version>"
git push origin wonzy_firebase-v<version>
```
Wait until the runtime is live before tagging `wonzy_firebase_generator-v<version>`. Follow
the run with `gh run watch`; the owner approves the environment.

## 4. After
- The version is on pub.dev, with score and API docs. Analysis can take a while.
- `gh release create <tag> --verify-tag --notes-file <changelog section>`.
- A new empty app installs it from pub.dev and builds.
- Close the milestone. Report in Turkish.

## When it goes wrong
- The workflow fails before publishing: fix through a PR, raise the patch version, tag again.
  Never move or reuse a tag.
- A broken version is live: ask the owner to retract it on pub.dev and ship a patch.
