#!/usr/bin/env python3
"""asks — the list of what one agent session waits on from its human.

Every question or decision the agent puts to the human goes here once. Only the human's answer
closes an item, and the close keeps his words. The final message of every turn ends with the
block `asks.py block` prints, so a question never drowns in scrollback.

USAGE
  asks.py add "<what to answer or decide, whose thing, what it costs if left>"
  asks.py list [--all]                   open and deferred items (--all: closed ones too)
  asks.py done N --how "«his words»"     close item N; refused without --how
  asks.py defer N --how "«his words»"    parked: no longer in «Від тебе:», listed under «Відкладено:»
  asks.py undefer N --how "«his words»"  back to open
  asks.py block                          the block for the end of the final message; nothing when empty
  asks.py selftest                       run every command against a temp HOME

Store: ~/.local/state/asks/<session>.json. Session: $ASKS_SESSION, else $AGTERM_SESSION_ID,
else a hash of the current directory. Python 3.9, stdlib only.
"""

import hashlib
import io
import json
import os
import re
import sys
import tempfile
import time
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

OPEN, DONE, DEFERRED = "open", "done", "deferred"


def session_id(cwd: str = "") -> str:
    sid = os.environ.get("ASKS_SESSION") or os.environ.get("AGTERM_SESSION_ID")
    if sid:
        return re.sub(r"[^\w.-]", "_", sid)   # an env value never walks out of the store
    return hashlib.sha1((cwd or os.getcwd()).encode()).hexdigest()[:12]


def store(cwd: str = "") -> Path:
    # Path.home() reads $HOME at call time, so the selftest can point it at a temp dir.
    return Path.home() / ".local" / "state" / "asks" / f"{session_id(cwd)}.json"


def load(cwd: str = "") -> list:
    try:
        return json.loads(store(cwd).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return []


def save(items: list) -> None:
    path = store()
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(items, ensure_ascii=False, indent=1), encoding="utf-8")
    tmp.replace(path)   # atomic: a crash never leaves half a file


def block(items: list) -> str:
    """The text for the end of the final message. '' when nothing is open or deferred. Pure."""
    out = []
    for state, head in ((OPEN, "Від тебе:"), (DEFERRED, "Відкладено:")):
        rows = [f"- #{i['n']} {i['text']}" for i in items if i["state"] == state]
        if rows:
            out += [head] + rows
    return "\n".join(out)


def flag(args: list, name: str) -> str:
    return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else ""


def main(argv: list) -> int:
    if not argv:
        print(__doc__.strip())
        return 2
    cmd, args = argv[0], argv[1:]
    items = load()
    if cmd == "add":
        text = " ".join(" ".join(args).split())
        if not text:
            print("asks: empty text", file=sys.stderr)
            return 2
        same = [i for i in items if i["state"] != DONE and i["text"] == text]
        if same:   # the same question twice is one ask
            print(f"#{same[0]['n']} already open")
            return 0
        items.append({"n": len(items) + 1, "text": text, "state": OPEN, "added": time.strftime("%F %T"), "how": ""})
        save(items)
        print(f"#{len(items)} added")
        return 0
    if cmd == "list":
        for i in items:
            if i["state"] != DONE or "--all" in args:
                print(f"#{i['n']} [{i['state']}] {i['text']}" + (f"  ← {i['how']}" if i["how"] else ""))
        return 0
    if cmd == "block":
        text = block(items)
        if text:
            print(text)
        return 0
    if cmd in ("done", "defer", "undefer"):
        how = flag(args, "--how").strip()
        if not args or not args[0].isdigit() or not how:
            print(f"asks: {cmd} N --how \"«his words»\" — only his answer closes or parks an ask", file=sys.stderr)
            return 2
        n = int(args[0])
        want = {"done": (OPEN, DEFERRED), "defer": (OPEN,), "undefer": (DEFERRED,)}[cmd]
        hit = [i for i in items if i["n"] == n]
        if not hit or hit[0]["state"] not in want:
            print(f"asks: #{n} is not {' or '.join(want)}", file=sys.stderr)
            return 2
        hit[0]["state"] = {"done": DONE, "defer": DEFERRED, "undefer": OPEN}[cmd]
        hit[0]["how"] = f"{time.strftime('%F %T')} {how}"
        save(items)
        print(f"#{n} {hit[0]['state']}")
        return 0
    if cmd == "selftest":
        return selftest()
    print(f"asks: unknown command {cmd!r}", file=sys.stderr)
    return 2


def run(*argv: str) -> "tuple":
    buf = io.StringIO()
    with redirect_stdout(buf), redirect_stderr(io.StringIO()):
        code = main(list(argv))
    return code, buf.getvalue()


def selftest() -> int:
    tmp = tempfile.mkdtemp()
    os.environ.update(HOME=tmp, ASKS_SESSION="selftest")
    checks = [
        (run("block"), (0, "")),
        (run("add", "Merge my PR now or after the release? Without it the fix waits a day."), (0, "#1 added\n")),
        (run("add", "Merge my PR now or after the release? Without it the fix waits a day."), (0, "#1 already open\n")),
        (run("add", "Which env var name: A or B?"), (0, "#2 added\n")),
        (run("add", "Rename the old script?"), (0, "#3 added\n")),
        (run("done", "1")[0], 2),                                   # no --how: refused
        (run("done", "1", "--how", "«now»"), (0, "#1 done\n")),
        (run("done", "1", "--how", "«again»")[0], 2),               # already closed
        (run("defer", "3", "--how", "«later»"), (0, "#3 deferred\n")),
        (run("block"), (0, "Від тебе:\n- #2 Which env var name: A or B?\nВідкладено:\n- #3 Rename the old script?\n")),
        (run("undefer", "3", "--how", "«back»"), (0, "#3 open\n")),
        (run("undefer", "3", "--how", "«back»")[0], 2),             # not deferred any more
        (run("list")[1].count("\n"), 2),
        (run("list", "--all")[1].count("\n"), 3),
        ("«now»" in run("list", "--all")[1], True),
        (run("add", "  ")[0], 2),
        (store().parent == Path(tmp) / ".local" / "state" / "asks", True),
    ]
    for k, (got, want) in enumerate(checks, 1):
        assert got == want, f"check {k}: got {got!r}, want {want!r}"
    print(f"selftest: ok ({len(checks)} checks)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
