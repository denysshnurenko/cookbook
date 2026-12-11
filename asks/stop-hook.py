#!/usr/bin/env python3
"""Claude Code Stop hook: a final message must end with «Від тебе:» while the session has open asks.

Reads the hook JSON from stdin, takes the last assistant text from the transcript, and when the
session has open asks but the text lacks a «Від тебе:» line (or leaves an open #N out), prints a
`{"decision": "block", "reason": ...}` so Claude writes the message again. Otherwise it prints
nothing. Always exit 0: a broken hook must never break a session. Python 3.9, stdlib only.
"""

import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import asks  # noqa: E402

FROM_YOU = re.compile(r"^[ \t>#*_]*Від тебе\s*\**\s*:", re.M)   # a line header, markdown bold allowed


def last_text(transcript: str) -> str:
    """The text of the last assistant entry that has any. shortcut: reads the whole file; tail it if transcripts get huge."""
    text = ""
    for line in Path(transcript).read_text(encoding="utf-8").splitlines():
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        msg = entry.get("message") or {}
        if entry.get("type") != "assistant" or not isinstance(msg.get("content"), list):
            continue
        parts = [c.get("text", "") for c in msg["content"] if c.get("type") == "text"]
        if any(p.strip() for p in parts):
            text = "\n".join(parts)
    return text


def main() -> None:
    hook = json.load(sys.stdin)
    if hook.get("stop_hook_active"):   # the second stop never blocks: one extra pass at most
        return
    items = asks.load(hook.get("cwd", ""))
    open_nums = [i["n"] for i in items if i["state"] == "open"]
    if not open_nums:
        return
    final = last_text(hook["transcript_path"])
    m = list(FROM_YOU.finditer(final))
    tail = final[m[-1].end():] if m else ""
    missing = [n for n in open_nums if not re.search(rf"#{n}\b", tail)]
    if not missing:
        return
    reason = ("The session has open asks for the human, and the final message " +
              ("has no «Від тебе:» block" if not m else f"leaves out {', '.join(f'#{n}' for n in missing)}") +
              ". Write the whole message again and end it with this block:\n\n" + asks.block(items))
    print(json.dumps({"decision": "block", "reason": reason}, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception:  # noqa: BLE001 — silent by contract
        pass
    sys.exit(0)
