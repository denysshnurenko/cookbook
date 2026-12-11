# nightly-retro — agent contract

A nightly, unattended look back at one day of Claude Code sessions. Its output is a list of
proposals. A proposal is never a change. Read this before you build, run or extend it.

## Pipeline

1. **extract** — cut the day (local calendar day) out of `~/.claude/projects/*/*.jsonl` into one
   markdown file per session. Lines: `[HH:MM] PROMPT: …`, `[HH:MM] PEER: …`, `[HH:MM] CLAUDE: …`,
   `[HH:MM] tool <Name>: <one-line summary>`. Drop tool output. Keep the human's messages queued
   mid-turn (a separate entry type). Skip headless helper runs and sessions with no conversation.
2. **step 1** — one cheap-model run per session, Read tool only, brief = part 1 of
   `brief.example.md`. The answer is a JSON array of findings.
3. **step 2** — one strong-model run, Read tools only, over all findings and the last 14 reports.
   Brief = part 2 of `brief.example.md`. The answer IS the report file.
4. **morning** — type ONE short line into the session that owns the harness: "read and do
   `<task.md>`". The task file holds the instructions.

## Invariants (do not break)

1. **The night is read-only.** No Edit, no Write, no Bash, normal permission mode. A night agent
   with edit tools and bypassed permissions is an unsafe agent. Refusing it is correct.
2. **Evidence or nothing.** Each finding carries session, time and a verbatim quote (the human's
   words, or 1–2 transcript lines). Never invent or paraphrase the human's words. Zero findings is
   a valid answer.
3. **Recurrence gate for rules.** Propose a new rule only for a miss seen on ≥ 2 separate days, or
   in ≥ 3 sessions on one day. A script bug needs no gate.
4. **One proposal = one rule + the file that should carry it + the exact text.** Open with one
   plain sentence of what changes for the human. An internal name needs a clause on what it is.
5. **Rules are never applied by the night or the morning session on their own.** Each rule becomes
   an ask (Yes/No). On "yes", a session edits the rule file, and a separate reviewer reads the change
   before the commit. Optional: the human may pre-approve a narrow class (bug fixes in the harness's
   own scripts, its own knowledge base). Those go straight to fix + reviewer + commit.
6. **Re-check old rules.** For every rule the last 14 reports added, say "holds" or "repeated:
   <where>".
7. **A count lists what it counted** (each item with its value, up to 10, then "… N more").
8. **A team rule is quoted as `origin/master` has it.** The night has no shell, so a pre-step writes
   the origin sha and the locally differing files per repo. A listed file is "not verified".
9. **One failing session never costs the night.** Catch per session. On bad JSON, keep the raw tail
   and retry once with the parser error in the prompt.
10. **Deliver once, late enough.** Wait until the composer is empty, up to a morning deadline. Never
    type over the human's unsent text.

## Self-care daemons (same watcher tick, no model)

- **Disk cleanup**: run under a free-space threshold with a cooldown. Write the stamp BEFORE the run.
  Prune only re-creatable things (unused images and build cache past a window, package-store and
  tool caches). Never volumes, containers or work that is not merged. Run from `$HOME`, not `/`.
  Log sizes of known places, so a fast drop shows what grew.
- **Memory brake**: SIGSTOP the youngest heavy test tree below a low-water mark, one per tick, and
  only while another heavy run is still going. SIGCONT the oldest paused one above a high-water mark.
  Pause, never kill.
- **Idle sleep**: replace an idle claude process with a tiny waiter. Any input resumes the SAME
  conversation. The waiter must look like an empty composer to the lanes that type into sessions.
- **Locks**: a zombie passes `kill -0`. Check `ps -o state=` before you trust a pid lock. Never
  remove a lock you do not own.

## Failure rules

- No sessions that day → write a one-line report, deliver nothing else.
- step 2 fails → the report says so in its first line. Do not stay silent.
- A night missed (weekend, machine off) → catch up the oldest first, at most 3 a run.
