# asks — agent contract

`asks.py` keeps the list of what this session waits on from its human. `stop-hook.py` blocks
the end of a turn while that list has open items and the final message does not show them.
Read this before you ask the human anything.

## When to add

- **Every question or decision you put to the human goes in once**, in prose too, not only in a
  dialog: `asks.py add "<text>"`. Run `asks.py list` first; the same text twice is a no-op.
- **Not an ask:** a question the human asked you. Answer it. Never add it, never close it.
- **Check before you ask.** If one command (git, gh, a file, a log) can answer it, run the
  command and act on the result. Ask only what needs the human.
- If no option can break anything a user touches, the worst case of asking is the work standing
  still for a day. Then pick the complete, cleaner option yourself and say so; do not ask.

## How to word an ask

One line, plain words:

1. **What it is and whose it is**: "your PR (branch fix/login)", not "the PR".
2. **What to answer or decide**: name the options and how they differ for the human.
3. **What it costs if left**: what waits or breaks, and whether it blocks you.

Good: `your PR (branch fix/login): merge now or after the release? The fix waits a day without it.`
Bad: `PR?` · `question 18` · `old format or new?` (an internal name is never the point).

## When to close

- `asks.py done N --how "«<the human's words>»"` the moment the human answered. `--how` is
  required and quotes the words they typed. Without a quote, the ask stays open.
- Part answered: close it and `add` what is left as a new ask.
- **Defer and undefer only on the human's word**: `asks.py defer N --how "«…»"`,
  `asks.py undefer N --how "«…»"`. Never park an ask on your own.
- Never ask the human to type "close N". If they already did what the ask asks, check it and
  close it with their words or the check's output in `--how`.

## The final-message block

While any ask is open, every final message ends with the block `asks.py block` prints:

```
Від тебе:
- #2 your PR (branch fix/login): merge now or after the release? The fix waits a day without it.
Відкладено:
- #3 rename the old script
```

- Every open #N gets its own line, the same line every turn. No re-explaining.
- Deferred items go only under `Відкладено:`, never under `Від тебе:`.
- A closed item never appears.
- Nothing open and nothing deferred → no block.
- If the Stop hook blocks you, write the WHOLE message again with the block at the end. Do not
  send only the block: the human may see only the last message.

## Commands

| command | effect | exit |
|---|---|---|
| `add "<text>"` | new open item, prints `#N added` (or `#N already open`) | 0; 2 on empty text |
| `list [--all]` | open + deferred items (`--all`: closed ones too) | 0 |
| `done N --how "«…»"` | open or deferred → done | 2 without `--how` or if not open/deferred |
| `defer N --how "«…»"` | open → deferred | 2 likewise |
| `undefer N --how "«…»"` | deferred → open | 2 likewise |
| `block` | the final-message block; nothing when empty | 0 |
| `selftest` | every command against a temp `HOME` | 0 or an assert |

Session key: `ASKS_SESSION`, else `AGTERM_SESSION_ID`, else a hash of the current directory.
Run `asks.py` from the directory the session started in, or set `ASKS_SESSION`.
