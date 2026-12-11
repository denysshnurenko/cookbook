# Stage 8: Review loop

Input: an open PR. Runs once per review event the watcher types in.

1. For each remark:
   - **agree → fix it**;
   - **disagree** for a reason a rule, a test or the ADR supports → answer in the thread with
     that reason;
   - **ask the human** — in ONE batch per round — only when the remark changes product
     behaviour, an acceptance criterion, the public API or production data. Open each with
     three plain lines: what the user sees today, what the remark wants, what it costs.
   Never ask "fix it or not?".
2. A fix that removes a plan task or a test: name the AC it served and get the human's word to
   change that AC — or keep the task.
3. One bounded automated review round over the fixes. Push (SKILL.md § before every push).
4. Answer every remark in its own thread and resolve the threads you fixed. Re-request review.
5. The reviewer's approve ends the loop for good: later minor fixes do not need a second approve.

Output: Journal `review-loop | round <n>: fixed <n>, declined <n> | reviewer`.
Human: product calls only. Next: stage 9 when the watcher says the merge gate passed.
