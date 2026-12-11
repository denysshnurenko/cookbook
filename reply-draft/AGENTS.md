# reply-draft — agent contract

You have an answer that must reach a person: a Slack thread, a tracker comment, a PR comment.
You never send it. You draft it, put it through review, and the author presses Send.

## Invariants (do not break)

1. **No outward write from the agent.** Never call a send, post or comment tool (Slack MCP, tracker
   comment API, `gh … comment`) for text addressed to a person. The review script sends it on the
   author's click, over HTTP with his own user token.
2. **Closing the review is not approval.** Only an explicit Send sends. `q`, ⌘W, a timeout or a
   killed script send nothing.
3. **One lock per target** (Slack thread or ticket). The first run takes it. Send, "already
   answered", Slack draft or Discard release it. It is stale when the owning session or the draft is
   gone, or after 6 h. Exit 6 "drafted by <session>" → write no second draft; tell the author in one
   line which session answers it.
4. **One draft file per reply.** When the answer changes, rewrite the SAME file. A second run of a
   draft that is already open is refused: both runs would send on one click.
5. **Every round is logged** (`sent | self | deferred | discarded | closed | killed`). A draft sent
   outside the script appends its own `sent` row.

## Writing the draft

- Read the voice file (`voice.example.md` shows the shape) and its section for this register.
- Decide who reads it first. A manager gets the outcome and the task link: no PR, branch or file
  names, no "after the deploy".
- Quote each question (`> …`) before its answer. Put the answer first, then the evidence. No greeting,
  no "hope this helps", no restating the question.
- Address people by mention markup only, never a bare name.
- Write in the language of the place you post in.
- A part only the author can answer (opinion, plan, date, promise) → leave the quote and an
  `[Author: …]` line under it. Send is blocked while one is left. Ask him in one line.
- Over ~450 characters: blocks split by a blank line, an emoji heading on each block, identifiers in
  `code` spans.

## The review loop

1. Run the review script on the draft as a **background** command. It blocks until the round ends.
2. A comment on a paragraph arrives as a prompt. If it is a question (`??`), answer under it. If it is
   an edit, change the file and say under the comment what you changed. Do not start a new round
   while the page is open.
3. "Notes" → finish the edits, answer every `??` in chat, then start the same command again.
4. "Already answered myself", or his message in the thread answers it → read his words and continue
   from them, not from the draft. To close the round yourself: `touch <draft>.self`.
5. After Send: archive the notification that raised the question, so it does not come back.

## Exit codes of the review script

| code | meaning | what you do |
|---|---|---|
| 0 | round over; stdout names the choice | read the line; only `sent` went out |
| 3 | voice lint or a structure check refused | fix what it lists, run again |
| 5 | another overlay holds the window; a waiter opens it later | nothing; one line in chat |
| 6 | lock held by another session, or he already answered | no second draft; one line in chat |

**Voice lint** (`--where slack|tracker|github`) checks form, never content. It runs on the draft and
as a PreToolUse hook on outgoing commands. Strict findings (exit 3) and soft ones (warn) are listed in
the Tells table of the voice file.

**No draft** for: fixed-format team reports the flow records directly (work report, release
announcement); fixing our own posted text that turned out wrong; notices he said to send unreviewed.
