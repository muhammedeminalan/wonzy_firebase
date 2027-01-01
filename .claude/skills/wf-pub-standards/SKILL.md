---
name: wf-pub-standards
description: pub.dev package standards, layout, pubspec, README, CHANGELOG, versions and score. Use when changing pubspec.yaml, exports, README, CHANGELOG or the example, and before every release.
---

# pub.dev standards

Sources: [package layout](https://dart.dev/tools/pub/package-layout),
[publishing](https://dart.dev/tools/pub/publishing),
[scoring](https://pub.dev/help/scoring). Re-read the scoring page before a release; it changes.

## Layout of each package
```
CHANGELOG.md  LICENSE  README.md  pubspec.yaml  analysis_options.yaml
lib/<package>.dart      # main entry library
lib/src/                # private
example/                # shown on pub.dev
test/
bin/                    # executables, listed under `executables:` when global
```
- Only `lib/*.dart` is public. Nothing exported from `src/` by accident: use `show`.
- No generated build output, `.refs/` or large assets in the archive. Read the file list of
  `dart pub publish --dry-run` every time.
- `LICENSE` and `README.md` exist **in each package**, not only at the root.

## pubspec
- `description`: 60–180 characters, plain, says what it does.
- `repository` points to the package folder; `issue_tracker`, `topics` (at most 5).
- Dependencies with caret or explicit ranges. The lower bound must really work:
  `flutter pub downgrade`, then analyze and test.
- No path or git dependencies. No `dependency_overrides` in a published package.
- `platforms:` only when detection is wrong.
- No unneeded dependency. Each one can block every user's upgrade.

## Score categories
File conventions · documentation (public API comments and an example) · platforms, WASM
ready · static analysis and formatting · up-to-date dependencies, including lower bounds.
Aim for the maximum. Explain any missing point in the PR.

## README
In this order: one sentence, who it is for, quick start that can be pasted, features with
short examples, **limits**, comparison, compatibility table, links. Links are absolute:
relative ones break on pub.dev. State that the project is not affiliated with Google.
No claim that a test, benchmark or source does not support.

## CHANGELOG
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). User-visible changes only, newest
first. The next version is on top, marked `(Unreleased)`: pana and `dart pub publish` look
for the version of the pubspec. Breaking changes with before and after code.

## Versions
Semantic versioning. Before 1.0: breaking raises the minor version, everything else the
patch. Both packages share major and minor. Published versions cannot be removed, only
retracted for a short time, so the check comes before publishing.
