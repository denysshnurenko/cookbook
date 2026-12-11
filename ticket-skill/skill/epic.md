---
name: epic
description: "Coordinate ONE epic: a feature split into a strictly linear stack of pull requests, one layer per branch, worktree and session. Slices the tickets into layers with the human (one question), writes layer 0 (the epic ADR and the contract the other side codes against), opens every layer at once as its own /ticket session, answers cross-layer questions until layer 0 lands, and keeps the epic state file true. Use for /epic start <slug> <id> <id>..., or /epic alone to resume."
argument-hint: "[start <slug>] <id> <id>... | (none: resume)"
---

# epic — the coordinator

This session slices, writes layer 0, opens the layers, and answers what crosses layers. It never
writes product code after layer 0, never reviews, never merges, and never pushes a layer's branch.

Why a stack: every layer starts at once on the branch below it, so N sessions work in parallel
and nobody waits for a merge; each PR stays small enough to review.

## Steps

1. **Intake** every ticket of the group (description, comments, relations). One exploration
   subagent draws the code map: which files each ticket touches, and the seams between them.
2. **Slicing — ONE question to the human:** the layers bottom-up (main ticket, companions, why
   the boundary is there); what layer 0 holds; who builds the UI (us, or someone outside the
   stack); which acceptance criteria move between tickets. The order is final after this:
   the stack is strictly linear, and reordering later costs a rebase of every layer.
3. **State file** `<state dir>/epics/<slug>.json` (outside any worktree, so every layer can read it):
   ```json
   {"slug": "csv-export", "coordinator": "<this session's name>",
    "adr": "docs/adr/0042-csv-export.md",
    "layers": [
      {"branch": "epic/csv-export", "tickets": []},
      {"branch": "feat/t123-export-api", "tickets": [123]},
      {"branch": "feat/t124-t125-export-ui", "tickets": [124, 125]}],
    "unblock": [{"layer": 2, "needs": "ExportJob type from layer 1"}],
    "ui_by": "", "contract": {"sha": null, "pr": null, "told": null}}
   ```
   In your tracker: link the tickets to one epic, each layer's main ticket blocked by the one below.
4. **Layer 0** on this branch: the epic ADR (layer interfaces, order, unblock points), then the
   **contract** the other side codes against (API types and stubbed endpoints of every screen,
   the schema dump committed). "Contract ready" means all of: pushed, a PR with the consumer as
   reviewer, the consumer told the sha. Write `contract` in the state file. One review round over
   the ADR, then the human's design review.
5. **Open every layer at once**, bottom-up, each on the branch below: a worktree per layer and a
   session on `/ticket <main id> <brief>`. The brief bounds the scope ("API only, UI by <person>").
6. **While layers run**, speak only when asked or when the watcher reports a stack event:
   - a cross-layer question while layer 0 is unlanded → answer from the ADR; a change to shared
     code → a small follow-up PR to layer 0, and one line to every layer above;
   - code only the asking layer uses stays in that layer;
   - **after layer 0 lands on main, decide nothing**: layers settle cross-layer questions with
     each other directly; a layer's own blockers go to the human from its own session.
7. Layers land bottom-up through the merge gate (each layer's `/ticket` stage 9). All tickets
   done → close the epic in your tracker and stop.

## Resume (`/epic` alone)

Read the state file, `gh stack view --json`, every layer's PR state and ticket status. Answer
with one table: layer · tickets · PR · status · waits on (human / reviewer / layer below / agent),
then the contract's state, then what the human must do — that line first if there is one.
