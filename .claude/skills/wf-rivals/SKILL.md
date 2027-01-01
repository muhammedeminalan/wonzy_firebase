---
name: wf-rivals
description: Re-checks rival packages, finds missing features and proposes ideas ranked by value. Use at the start of a phase, or when the owner asks for "fikir", "eksik ne var" or a competitor analysis.
---

# Rivals and ideas

1. Run the `wf-rival-analyst` agent. It returns evidence, not opinions.
2. Compare with `docs/feature-matrix.md`. Update rows through a PR (`docs: refresh feature matrix`).
   A feature that a page does not mention is `–`, never `no`. Use `no` only after searching the source.
3. Look for needs in three more places: open issues of rivals and FlutterFire with many
   reactions, friction found while using the package in the owner's apps, and steps of
   `gu_data` that still need hand-written code.
4. Report at most five ideas to the owner in Turkish:

| Idea | Who needs it, with a link | Who has it | Cost (S, M, L) | Risk | Recommendation |
|---|---|---|---|---|---|

Say plainly when something is not worth building. An idea enters the roadmap only after the
owner accepts it, as a new task with acceptance criteria.

Do not copy rival code or text.
