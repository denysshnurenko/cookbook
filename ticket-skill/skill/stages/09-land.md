# Stage 9: Land

Input: the watcher typed "merge gate passed" for this PR.

1. Check the gate yourself, do not trust the line alone:
   `gh pr view <n> --json reviews,labels,statusCheckRollup,mergeable` — approved, `self-reviewed`
   (or a waiver label), checks green, mergeable, and your tracker's gate if you have one.
   One missing → say which and stop.
2. Commits after the last review round → one short review round first.
3. **Stacked layer:** a PR whose base is still the layer below never lands. Gate otherwise green
   → Journal `land | waiting: layer below | agent` and stop. When the watcher says "you are the
   bottom now": `git fetch origin && git rebase origin/<main>`, push `--force-with-lease`, go on.
4. Merge (`gh pr merge`, or `gh stack merge` in a stack) and read what the merge triggers
   (deploy workflows) before you call it done.
5. Arm a background watch on the merge's workflow runs if no watcher covers them.

Output: Journal `land | merged <sha> | CI`. Human: none. Next: stage 10.
