# ticket-skill — agent contract

Two skills: `ticket` drives ONE ticket from intake to hand-off in its own worktree and session;
`epic` coordinates a feature split into a linear stack of layers, each layer driven by `ticket`.
Read this before you change a stage, add one, or run the skills in a new repo.

## Invariants (do not break)

1. **One ticket = one worktree = one session.** On the main checkout, stop and say so. The
   branch name carries the ticket id (`feat/t123-…`), so `/ticket` alone can find it.
2. **Read the stage file before you start or resume a stage.** Never act on a stage from memory
   of the index. After a compaction, a `claude --resume`, or a watcher line that names a stage,
   read that file again.
3. **The current stage is never stored.** Stage 0 computes it from ground truth every time.
   The state file holds only what ground truth cannot give back.
4. **Every stage boundary appends one Journal line.** Append-only. A stage whose output already
   exists is skipped; that is what makes a resume cheap.
5. **The human is asked in three places only:** the grill batch, the design review, the
   self-review. In the review loop, only remarks that change product behaviour, an acceptance
   criterion, the public API or production data go to the human. Everything else: decide, act,
   and state the assumption in one line.
6. **No polling.** External events (a review, merge gate green, a tracker change, the layer below
   moved) are typed into the session by a watcher (see `../watchers/`). The skill never loops on
   `gh` or the tracker. A wait on something no watcher covers gets a background watch armed in
   the same turn, and the watch exits only on the state it waits for (an empty or failed answer is
   not a state).
7. **Never merge before the merge gate says green.** Never put `self-reviewed` on a PR the human
   did not look at.
8. **What a check builds, the check removes** (docker images, dumps, throwaway containers) in
   the same turn. The worktree's own DB and `node_modules` stay.

## The state file

`.harness/ticket.md` in the worktree root. Never committed (add `.harness/` to
`.git/info/exclude`). A file the ticket must run again later (a data fix, a query) lives under
`.harness/` too and Facts point to it, never the session scratchpad.

```
# T-123 · feat/t123-csv-export · started 2026-12-01T09:00Z

## Facts
issue: T-123          kind: feature     shape: standalone
decisions: separator is ";" (human, grill Q2) · empty export returns a header row (from code)
adr: docs/adr/0042-csv-export.md   plan: docs/plans/20261201-t123-csv-export.md
design_review: ok 3f2a9c1
implemented: 9b1e4d7
pr: #57 base=main     reviewer: <login>
self-review: offered 2026-12-02T14:05Z

## Journal
2026-12-01T09:02Z | intake | done | agent
2026-12-01T09:20Z | grill | 3 questions asked | human
2026-12-01T09:48Z | grill | answered, description updated | agent
2026-12-02T14:05Z | pr | #57 opened, self-review offered | human
2026-12-02T14:06Z | review loop | waiting | reviewer
```

Journal fields: ISO UTC time with minutes · stage token · what happened · **whose move it is
NOW** (`agent`, `human`, `reviewer`, `CI`, or `waiting: <person> on <what>`), never who made the
move. Stage tokens per kind: feature/refactor `intake grill design implement verify review pr
self-review review-loop land`; bug replaces `design implement` with `repro fix`.

`kind:` is one bare word (`feature|bug|refactor|research`); the reason for it goes to
`decisions:`. A research ticket ends in a document after the grill instead of stages 3–9.

## Resume algorithm (stage 0)

Run in this order, stop at the first rule that matches:

1. Read Facts. Then ground truth: `git status --short`, `git log origin/<main>..HEAD --oneline`,
   `gh pr list --head <branch> --state all --json number,state,reviews,labels`, the ticket's
   status in your tracker.
2. Ticket done or cancelled → stage 10 (hand-off) if its proof is missing, else say so and stop.
3. PR merged → stage 10. PR open: no `self-review:` line → stage 7; approved and merge gate
   green → stage 9; anything else (remarks open, no review yet) → stage 8.
4. No PR, commits ahead and `implemented:` set → stage 5, or stage 6 if Verify's Journal line
   names the current HEAD.
5. `plan:` set and the plan has unticked `- [ ]` items → stage 4. A dirty tree or a task commit
   with its boxes still open means a task failed mid-way: name it before anything runs again.
6. `plan:` set, no `design_review: ok <sha>`, or `git diff --quiet <sha> HEAD -- <plan> <adr>`
   fails → stage 3 (design review).
7. `decisions:` set → stage 3 (bug: stage 4). Facts exist without decisions → stage 2. No state
   file → stage 1.

Say one line («T-123: stage 6, no PR yet») and continue from that stage in the same turn.
After a new claude process, a subagent or background command from before is gone and will never
report: check what it left (git, files) and finish the rest yourself.

## Adding or changing a stage

- One file per stage: `skill/stages/NN-<name>.md`, 10–30 lines, starting with `# Stage N: Name`,
  then `Input:` (what must be true), the steps, `Output:` (what Facts and Journal get), and
  `Human:` (none, or exactly what is asked).
- Add the row to the stage table in `SKILL.md`, and the rule to stage 0's algorithm that detects
  "this stage is where we are" from ground truth. A stage that stage 0 cannot detect is a bug.
- A rule that holds in every stage goes to `SKILL.md` (§ Rules), not into one stage file.
- New Facts keys: only for things git, gh and the tracker cannot give back.

## Epic contract

- State: one json file per epic (example in `skill/epic.md`), outside any worktree, so every
  layer session can read it.
- The stack is strictly linear and fixed at slicing time; reordering later is expensive.
- Layer 0 is the coordinator's own branch: the ADR and the contract the other side codes
  against. "Contract ready" means pushed, with a PR, and the consumer told the sha.
- Layers open all at once, each on the branch below; they land bottom-up through the merge gate.
- The coordinator never reviews, merges, rebases or pushes a layer's branch. After layer 0 is on
  main it decides nothing: layers settle cross-layer questions with each other directly.
- A layer's session rebases on its parent when the watcher says the layer below moved.
