# Stage 3: Design

Feature and refactor only. A bug or a trivial change skips it.

Input: `decisions:` in Facts.

1. Catch up first: `git fetch origin`; if the branch is far behind the main branch, or the repo's
   rules / ADRs changed there, rebase before you plan.
2. ADR only when the grill produced a decision with real alternatives. Next free number from the
   ADR index AND from ADR files added on unmerged remote branches. Every sentence that names
   existing code cites the `file:line` it was read at. Delivery details (feature flags, deploy
   order) stay out of the ADR; they go to the plan.
3. Plan in `docs/plans/<date>-<id>-<slug>.md`: Overview, Context, `### Task N:` sections with
   `- [ ]` items (tests are their own items; each task ends with "run tests — must pass"), and
   an **AC trace** table: every acceptance criterion → ADR section / task → test.
   Plan only what the ACs name; behaviour they do not name stays as it is.
4. New behaviour gets its own switch: never give an existing field or flag a second meaning.
5. One bounded automated review round over the documents only (a reviewer agent, optionally a
   second model). Fix what is confirmed. Commit ADR + plan.
6. **Design review:** open plan + ADR for the human (a diff viewer, a doc page). Their notes →
   fix the documents, commit, open again. Verdict ok → Facts `design_review: ok <HEAD sha>`.
   "Later" → Journal `design | waiting: design review | human`, end the turn.

Output: `adr:`, `plan:`, `design_review:` in Facts. Human: the verdict. Next: stage 4.
