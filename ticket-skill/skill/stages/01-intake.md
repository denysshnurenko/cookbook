# Stage 1: Intake

Input: no state file, or Facts without `issue:`.

1. Read the ticket WHOLE from your tracker: description, every comment, relations, the linked
   request, every attachment and link (mockups, specs, chat threads). A spec section you could
   not open is written down as unread, never guessed.
2. A relation "blocked by" whose issue is still open → stop, say which.
3. Pick `kind` (feature | bug | refactor | research) from the labels, the branch type and the
   text. One bare word; the reason goes to `decisions:`.
4. A due date named for an OUTSIDE reason (a client, a contract, an event) → Facts
   `deadline: <date> — <who named it, where>`.
5. Create `.harness/ticket.md` with the header line, `## Facts` (`issue`, `kind`, `sources`:
   every file you read) and `## Journal`.
6. Move the card to In Progress in your tracker and assign it, if it is not already.

Output: Facts written. Journal `<ISO> | intake | done | agent`. Human: none.
Next: stage 2 in the same turn.
