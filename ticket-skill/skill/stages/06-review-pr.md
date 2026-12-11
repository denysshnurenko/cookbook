# Stage 6: Review + PR

Input: Verify green on the current HEAD.

1. A long conversation hands this stage to a fresh one first: make sure the tree is clean and
   Facts hold everything only this conversation knows (decisions, what waits on whom), then
   restart the session on `/ticket <id>`. Stage 0 picks up from here.
2. One automated review round over the whole diff against the main branch (a reviewer agent or
   a multi-agent review tool), with the ACs in its context. Fix every confirmed finding, then
   one short re-review of the fixes. Record `review: rounds=<n> fixed=<n> rejected=<n>`.
3. Your pre-merge gate, if you have one (a full regression run, a validation report on the
   ticket). Its verdict is quoted, never paraphrased; anything but a pass → stop and say so.
4. Push and open the PR: title with the ticket id, body with what changed, how to check it, and
   the AC trace. Request the reviewer. Link the PR to the ticket in your tracker.
5. Move the card to Code Review (or your equivalent).

Output: Facts `pr: #<n> base=<branch>`, `reviewer:`. Journal `pr | #<n> opened | agent`.
Human: none. Next: stage 7 in the SAME turn.
