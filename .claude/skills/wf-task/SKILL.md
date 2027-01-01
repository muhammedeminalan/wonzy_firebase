---
name: wf-task
description: Runs one roadmap task (WF-xx) from issue to merged PR. Use when the owner says "devam", "sıradaki görev", "next task" or names a WF id.
argument-hint: "[WF-xx]"
---

# Run one task

Task: `$ARGUMENTS`. If empty, take the first open issue of the current milestone in roadmap order.

Copy this checklist and keep it updated.

- [ ] 1. Preconditions
- [ ] 2. Read
- [ ] 3. Plan and approval
- [ ] 4. Branch
- [ ] 5. Build in small commits
- [ ] 6. Verify
- [ ] 7. Review
- [ ] 8. PR
- [ ] 9. Merge and report

## 1. Preconditions
Working tree clean, `main` up to date, earlier tasks merged. If the task has no issue,
create it from `docs/roadmap.md` with its acceptance criteria as checkboxes.

## 2. Read
The roadmap entry, the design sections and ADRs it names, and **every** reference in it
(`docs/references.md`). Open the source and its tests, not only the name. For an SDK call,
open the resolved version in the pub cache.

## 3. Plan
In plan mode, write:
- what the reference does today, with file and line, and what changes;
- public API as Dart signatures;
- files to add or change;
- the test list, by name, one per acceptance criterion plus edge cases;
- the commit list, in order;
- open questions. Ask them now with `AskUserQuestion`.

Wait for approval.

## 4. Branch
Name from the roadmap. See `wf-git-flow`.

## 5. Build
For each planned commit: write the failing test, see it fail for the right reason,
implement, see it pass, commit. Load the skill that fits: `wf-firestore-runtime`,
`wf-codegen`, `wf-native`, `wf-api-design`, `wf-testing`.

If reality contradicts the plan, **stop**, explain and ask. Do not improvise.

## 6. Verify
`bash tool/check.sh`. Read the output. Fix causes; never delete, skip or weaken a test to
get green. After three failed attempts at the same problem, stop and report what you know.

## 7. Review
Run in parallel, with the diff as input:

| Agent | When |
|---|---|
| `wf-api-reviewer` | public API changed |
| `wf-test-auditor` | always |
| `wf-codegen-reviewer` | generator changed |
| `wf-security-reviewer` | Rules, Auth, Storage, workflows or logging changed |
| `wf-pub-auditor` | pubspec, README, CHANGELOG, example or exports changed |

Check each finding against the code before acting on it. Fix critical and important ones,
each in its own commit, then run step 6 again.

## 8. PR
Push and open the PR with the template. Paste real output under "Evidence". Wait with
`gh pr checks --watch`.

## 9. Merge and report
When every check is green: `gh pr merge --merge --delete-branch`, update `main`, confirm
the issue closed. Report in Turkish, at most eight lines: what changed, evidence, PR link,
next task. Stop at a phase gate; otherwise continue with the next plan.
