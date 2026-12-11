# process-map — agent contract

`process.json` describes how tickets move through the team's tracker board: who is who, what each
status means, whose move it is (`ball`), and who moves the ticket on. `process-skill.py` renders it
into a Claude Code skill. Read this before you change the JSON or talk about a status.

## Invariants (do not break)

1. **Never infer a status's meaning from its name or its position on the board.** Look it up in
   the generated skill (or the JSON). A status that is not listed: say so, do not guess.
2. **`"next": null` means "not confirmed".** Ask a human before you say where the ticket goes.
   A missing `next` key means nobody wrote it down; do not invent one either.
3. **`"active": false`** means the column exists but is not used. Do not plan a ticket through it.
4. **Match people by id, write them by `short`.** Aliases are for recognising a name in the
   tracker, chat or GitHub. Never address a person by an alias, and never translate a spelling
   into another name.
5. **The JSON is the source; SKILL.md is a build artifact.** Edit the JSON, re-run the generator.
   An edit made in SKILL.md is lost on the next run.
6. **Write only what the team said.** A new status, owner or `next` comes from a human or from the
   tracker's status list, with the date. If you are not sure, set `"next": null`.

## Schema

| key | values | meaning |
|---|---|---|
| `skill.name` / `skill.description` | string | the skill's frontmatter; `description` decides when it loads |
| `people.<tracker id>` | `short`, `aliases[]`, `role`, `github?`, `call?`, `is_me?` | exactly one person has `is_me: true` |
| `conventions.<key>` | string, or `{means, note?, marker?}` | team rules that are not a single status |
| `teams.<id>.watched` | bool | `false` = listed only so agents know the team exists |
| `statuses.<name>.ball` | `me` · `me_always` · `others` · `rare` · `nobody` | whose move it is |
| `statuses.<name>.owner` | a person id · `assignee` · free text | who moves the ticket on |
| `statuses.<name>.next` | status name · `null` | where it goes; `null` = ask |
| `statuses.<name>.autofix` / `autofix_next` | bool / status name | tooling acts on it by itself, then moves it to `autofix_next` |
| `statuses.<name>.rare_note` / `active` / `terminal` | string / bool / bool | why `rare` is sometimes yours · `false` = not in use · end of the board |

Keys that start with `_` (top level, `people`, `conventions`) are comments; the generator skips them.

## Generator

```bash
python3 process-skill.py [SRC] [--out PATH]
```

- `SRC` defaults to `process.json` next to the script. Without `--out` it prints to stdout.
- Exit 1 with a message on stderr when the file is missing, is not JSON, or lacks a required key.
- After a change to the JSON, run it and read the table: every status shows a ball and an owner.
