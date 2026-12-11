# Stage 2: Grill

The human's answers are cheap; the human's attention is not. Ask once, ask well.

Input: Facts from intake.

1. Write the hard questions: scope edges, edge cases, what "done" means, what the description
   does not say, collisions with neighbouring tickets, anything with two readings.
   - Mark every acceptance criterion that says HOW instead of WHAT (a library, a cache, a
     storage, a code shape). If it limits the design or forces a workaround, it is a question:
     quote it, give its cost in the code (`file:line`), offer it rewritten as what the user gets.
   - Check every AC line and every mockup against the sources. A mismatch is a question, both
     sides quoted.
   - A refactor first asks what must NOT change (API, behaviour, data, speed).
2. Answer each from evidence first: code, git history, earlier ADRs, related tickets. Write the
   answer WITH the evidence (`file:line`, commit). Most questions end here.
3. Optional: give the list to a second model (e.g. Codex) to check your evidence and add missed
   questions. Verify every claim it makes yourself before you use it.
4. What is left — no evidence settles it, or it is a product choice — goes to the human in ONE
   batch: a few plain lines on the goal first, then numbered questions, each with context and a
   recommended option. A question for a colleague goes to them on the ticket; record
   `waiting: <who> on <what>` and go on with what does not depend on it.
5. Merge the outcome into the ticket description in place (keep what others wrote): Context,
   Acceptance criteria, Out of scope, Decisions, How to check.

Output: `decisions:` in Facts. Journal `grill | <n> asked | human`, then
`grill | answered, description updated | agent` (zero questions: `grill | no questions | agent`).
Human: the one batch. Next: stage 3 (bug: 4) in the same turn as step 5.
