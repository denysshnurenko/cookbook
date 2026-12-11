---
name: ticket
description: "Drive ONE ticket end to end in its own git worktree and session: intake, grill (hard questions answered from the code first, the rest to the human in one batch), ADR and plan with a human design review, implementation (one subagent per plan task), verify, review and PR, self-review, the review loop, landing when the merge gate is green, hand-off. Keeps .harness/ticket.md so a resumed or compacted session re-derives nothing. Use for /ticket, /ticket <id>, 'take this ticket', 'continue the ticket', and when a watcher types 'run skill ticket'. NOT for releases or work with no ticket."
argument-hint: "[<ticket id>]"
---

# ticket — one ticket, end to end

**Before you start or resume stage N, Read its file from `stages/` in this skill's directory.
Never act on a stage from memory of this index.** After a compaction, a `claude --resume`, or a
watcher line that names a stage, Read that file again.

This skill is an orchestrator: it owns the ORDER, the state file and the few human touchpoints.
Each stage uses tools and skills that already exist (tests, review tools, your tracker's MCP).

## Preconditions

1. The cwd is a git worktree whose branch carries the ticket id (or `/ticket <id>` matches it).
   On the main checkout: stop, say a ticket needs its own worktree.
2. `gh` is authenticated and your tracker answers.
3. Nothing the ticket is blocked by is still open in your tracker. Otherwise stop and say what.

## Stages

| # | Stage | What it does | Human | File |
|---|---|---|---|---|
| 0 | Resume | compute where the ticket is from git, gh, the tracker, Facts | — | `stages/00-resume.md` |
| 1 | Intake | read the ticket whole; write Facts; card to In Progress | — | `stages/01-intake.md` |
| 2 | Grill | hard questions; answer from code; the rest in ONE batch | answers | `stages/02-grill.md` |
| 3 | Design | ADR (if real alternatives) + plan; design review | verdict | `stages/03-design.md` |
| 4 | Implement | one subagent per plan task; bug: repro + fix here | — | `stages/04-implement.md` |
| 5 | Verify | tests, type-check, lint, this branch's e2e | — | `stages/05-verify.md` |
| 6 | Review + PR | automated review round, pre-merge gate, open the PR | — | `stages/06-review-pr.md` |
| 7 | Self-review | open the diff for the human in the same turn as the PR | a look | `stages/07-self-review.md` |
| 8 | Review loop | reviewer remarks until approve | product calls only | `stages/08-review-loop.md` |
| 9 | Land | merge when the watcher says the merge gate is green | — | `stages/09-land.md` |
| 10 | Hand-off | proof on the merge sha, card moved, leftovers routed | — | `stages/10-hand-off.md` |

A bug skips stage 3. Every stage ends with one Journal line. A stage whose output already exists
is skipped.

## State file: `.harness/ticket.md`

In the worktree root, never committed (`.harness/` is in `.git/info/exclude`). Two sections:

- `## Facts` — only what git, gh and the tracker cannot give back: `issue`, `kind`
  (feature|bug|refactor|research, one bare word), `decisions`, `adr`, `plan`,
  `design_review: ok <sha>`, `implemented: <sha>`, `pr`, `self-review: offered|done <ISO>`,
  `repro`, `root_cause`. **The current stage is never stored.**
- `## Journal` — append-only, one line per stage boundary and per review round:
  `<ISO UTC with minutes> | <stage> | <what happened> | <whose move it is NOW>`.
  The last field is `agent`, `human`, `reviewer`, `CI`, or `waiting: <person> on <what>`.

Update the file in the same turn as the event it records, before you report it.

## Rules for every stage

- **External events are delivered, never polled.** A watcher types review events, "merge gate
  passed", "the ticket changed" into this session. For a wait no watcher covers (a PR you depend
  on, a deploy), arm a background watch in the same turn; it exits only on the awaited state.
- **After the grill, no blocking dialog.** Reversible and yours to judge → decide, say the
  assumption in one line. Nothing can move without the human → ask at the END of the turn, stop.
- **A claim names its check.** "merged", "green", "deployed" quote the command output behind it.
- **What a check builds, the check removes** in the same turn.
- **Before every push:** `git fetch origin`; if `HEAD..origin/<branch>` is not empty, someone
  else pushed — pull or stop and ask, never force over it.

## Never

- Merge before the merge gate is green. Put `self-reviewed` on a PR the human has not seen.
- Ask the human "fix it or not?" about a review remark (stage 8 says who decides).
- Post "started / PR opened" progress comments on the ticket.
- Re-read the whole ticket or re-run a finished stage on resume.
- Remove the worktree or the branch before the ticket is Done.
