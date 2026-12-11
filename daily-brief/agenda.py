#!/usr/bin/env python3
"""agenda — things to raise at the next daily standup; the daily brief reminds you of them.

    agenda.py add <text> [--from <session name>]   # note one item
    agenda.py list                                  # open items, oldest first
    agenda.py shown                                 # the brief showed them: move all to the archive

The brief prints the open items to YOU in the chat (never into the Slack canvas: the team reads
that) and then calls `shown`. An item you did not get to is noted again by hand.

Store: $AGENDA_FILE, default ~/.local/state/standup/agenda.json. Python 3.9+, stdlib.
"""

import json
import os
import sys
import time
from pathlib import Path

FILE = Path(os.environ.get("AGENDA_FILE") or "~/.local/state/standup/agenda.json").expanduser()


def load() -> dict:
    try:
        return json.loads(FILE.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {"open": [], "archive": []}
    except ValueError:
        sys.exit(f"agenda: {FILE} is not valid JSON — fix or move it; nothing was changed")


def save(d: dict) -> None:
    FILE.parent.mkdir(parents=True, exist_ok=True)
    d["archive"] = d.get("archive", [])[-200:]
    tmp = FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
    tmp.replace(FILE)   # atomic: a crash never leaves half a file


def main(argv: list) -> int:
    d = load()
    if argv[:1] == ["add"] and len(argv) > 1:
        src = argv[argv.index("--from") + 1] if "--from" in argv[:-1] else ""
        words = [a for i, a in enumerate(argv[1:], 1) if a != "--from" and argv[i - 1] != "--from"]
        d["open"].append({"at": time.strftime("%F %H:%M"), "text": " ".join(words), "from": src})
        save(d)
        print(f"🗣 на дейлік: {' '.join(words)}  ({len(d['open'])} у списку)")
    elif argv[:1] == ["list"]:
        for i, it in enumerate(d["open"], 1):
            print(f"{i}. {it['text']}" + (f"  · {it['from']}" if it.get("from") else "") + f"  · {it['at']}")
        if not d["open"]:
            print("(порожньо)")
    elif argv[:1] == ["shown"]:
        now = time.strftime("%F %H:%M")
        d["archive"] += [dict(it, shown=now) for it in d["open"]]
        n, d["open"] = len(d["open"]), []
        save(d)
        print(f"{n} archived")
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
