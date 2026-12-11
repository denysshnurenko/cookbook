# Stage 0: Resume

Runs on every `/ticket` call. Computes where the ticket is; never trusts memory of the
conversation.

Input: a worktree for the ticket (see SKILL.md § Preconditions).

1. Read `.harness/ticket.md` Facts. No file → stage 1.
2. Read ground truth:
   - `git status --short` and `git log origin/<main>..HEAD --oneline`;
   - `gh pr list --head <branch> --state all --json number,state,reviews,labels`;
   - the ticket's status in your tracker.
3. Pick the stage, first match wins:
   - ticket done → stage 10, or stop if hand-off already has its Journal line;
   - PR merged → stage 10;
   - PR open: no `self-review:` → 7; approved and merge gate green → 9; else → 8;
   - `implemented:` set, no PR → 5 (or 6 if Verify's Journal line names the current HEAD);
   - plan has unticked `- [ ]` items → 4 (a dirty tree or a task commit with open boxes =
     a failed task: name it before anything runs again);
   - `plan:` set without `design_review: ok <sha>`, or plan/ADR changed since `<sha>` → 3;
   - `decisions:` set → 3 (bug: 4); Facts without decisions → 2.
4. After a new claude process: a subagent or background job from before is gone and will not
   report. Check what it left (git, files) and finish the rest yourself.
5. Say one line — "T-123: stage 6, no PR yet" — and continue that stage in the same turn.

Output: nothing new in Facts. Human: none.
