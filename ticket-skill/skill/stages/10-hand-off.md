# Stage 10: Hand-off

Input: the PR is merged.

1. **Proof first.** Do not say "merged and deployed" until both hold:
   - every workflow run on the merge sha is completed and green
     (`gh run list --commit <sha> --json name,status,conclusion`; an empty list right after the
     merge means "not started yet", wait);
   - a live check on the target environment passed (your own probe of the change, quoted).
   Either missing → Journal `land | waiting: <which run or check> | agent`, a background watch
   armed, and the hand-off says what it waits on.
2. Move the card to the column after merge (Ready for Testing or your equivalent). Mark the
   QA findings this fix answers as fixed, with the PR link.
3. Write what was done for the reader of the ticket (a work report, not a progress comment).
4. Route the leftovers: a second defect in the same chain was fixed already in stage 4; a real
   but separate issue → a new ticket or a backlog item, linked; nothing lives only in chat.
5. Stop local dev servers and test stacks. Keep the worktree and branch until the ticket is Done;
   the watcher offers the teardown then.

Output: Journal `land | handed off | QA`. Human: none.
