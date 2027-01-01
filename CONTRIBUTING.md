# Contributing

Thank you for helping. Issues and pull requests are in English.

1. Open or pick an issue first, so nobody builds the same thing twice. Changes to public
   API need agreement in the issue before code.
2. Set up:
   ```bash
   git config core.hooksPath .githooks
   flutter pub get
   ```
   You need Flutter, Node.js for the git hooks, and Java for the Firestore emulator.
3. Branch from `main`: `feat/<issue>-<slug>` or `fix/<issue>-<slug>`.
4. Make a few commits, each a whole change with its tests and docs, in
   [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) format:
   `fix(firestore): keep the cursor on equal sort values`. They stay in the history.
5. The READMEs and the guides in `doc/` also exist in Turkish, as `*.tr.md` next to the English
   file, with a short part in the README of each package. Those of the examples do not. Change
   both languages in the same pull request: a test compares their code and their sections. Ask
   there if you need help with the Turkish text.
6. Run `bash tool/check.sh`. It is the same gate as in CI.
7. Open a pull request with the template. CI must be green before merging.

A bug fix starts with a test that fails. Public members need doc comments. Design decisions
are in [docs/adr](docs/adr/README.md); propose a new ADR to change one.

By contributing you agree that your work is released under the MIT license and that you
follow the [code of conduct](CODE_OF_CONDUCT.md).
