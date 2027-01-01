---
name: wf-bootstrap
description: Creates the public GitHub repository for wonzy_firebase and prepares it for branch and PR work (task WF-01). Run once, only when the owner types /wf-bootstrap.
disable-model-invocation: true
---

# Bootstrap (WF-01)

The owner has asked for a **public** open source repository, created before any code.

## 1. Check the machine

Run and report in one table: `git --version`, `gh --version`, `gh auth status`,
`flutter --version`, `dart --version`, `node --version`. Stop if `gh` is not logged in and
ask the owner to run `gh auth login` himself. Never ask for a token.

Confirm that `gh api user -q .login` is `muhammedeminalan`.

## 2. Check the names

| Name | Check |
|---|---|
| `wonzy_firebase` | `https://pub.dev/api/packages/wonzy_firebase` returns 404 |
| `wonzy_firebase_generator` | same |
| Repository | `gh repo view muhammedeminalan/wonzy_firebase` fails |

If a name is taken, **stop** and propose three alternatives with `AskUserQuestion`. After a
rename, replace the old name in every file of this folder and show the diff.

## 3. Safety check before going public

- No secrets, keys, `google-services.json`, `GoogleService-Info.plist` or `.env`.
- `.refs/` and `prompts/` are ignored by git.
- `git config user.name` and `user.email` are set. The email becomes public: show it and
  ask whether to use the GitHub `noreply` address.

## 4. Create

```bash
git init -b main
git config core.hooksPath .githooks
chmod +x .githooks/* tool/*.sh
git add -A && git status --short
git commit -m "chore: initial commit"
gh repo create muhammedeminalan/wonzy_firebase --public --source . --remote origin \
  --description "Typed results, soft delete, pagination and code generation for Firebase in Flutter."
git push -u origin main
```

## 5. Configure

```bash
gh repo edit --enable-issues --enable-merge-commit --enable-squash-merge=false \
  --enable-rebase-merge=false --delete-branch-on-merge \
  --add-topic flutter --add-topic dart --add-topic firebase --add-topic firestore --add-topic code-generation
```

Create labels `type: feature`, `type: fix`, `type: docs`, `type: chore`, `blocked`, and one
milestone per phase in `docs/roadmap.md` (`gh api repos/{owner}/{repo}/milestones -f title=...`).
Open issues for **phase 0 only**; later phases get theirs when they start.

Protect `main`: PR required, 0 approvals (single maintainer, GitHub does not allow
self-approval), no force push, no deletion. Read the current GitHub API docs for the
payload. Add `ci-ok` as a required check in `WF-04`, once it has run at least once.

## 6. Prove it

Show the output of `gh repo view --json visibility,url,defaultBranchRef` and try a direct
commit on `main`: the local hook must reject it. Then run `bash tool/fetch_refs.sh`.

Report in Turkish: link, what was configured, next task (`WF-02`).
