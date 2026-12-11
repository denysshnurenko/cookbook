# Stage 7: Self-review

Input: the PR exists.

1. In the same turn that reports the PR URL, open the diff for the human without being asked:
   "done, have a look". A diff viewer with inline notes, or the PR itself — never just a link
   plus "say ok".
2. Check that the viewer really opened (its process is alive) before you say it did.
3. Facts `self-review: offered <ISO>`.
4. The human's notes are handled like review remarks (stage 8 rules). Their ok → add the label
   `self-reviewed` to the PR and Facts `self-review: done <ISO>`.
5. The self-review is not a blocking wait: if the human does not look, go on; the reviewer was
   already requested. Never add `self-reviewed` yourself without their look.

Output: Journal `self-review | offered | human`. Human: a look at the diff.
Next: stage 8 (the watcher brings review events).
