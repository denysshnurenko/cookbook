#!/usr/bin/env python3
"""process-skill — render a team's process.json into a Claude Code skill (SKILL.md).

The JSON is the source; the skill is a build artifact. Scripts read the JSON (`ball`,
`autofix_next`, ids); a model working a ticket reads the skill, in its context, without running
anything. Editing both by hand means keeping them in step by hand, so only the JSON is edited.

USAGE
    process-skill.py                          # reads process.json next to this script, prints
    process-skill.py my-team.json             # another source
    process-skill.py --out ~/.claude/skills/team-process/SKILL.md

Python 3.9+, stdlib only.
"""

import argparse
import json
import sys
from pathlib import Path

BALL = {
    "me": "**mine** (when assigned to me)",
    "me_always": "**MINE ALWAYS** (release duty, whoever it is assigned to)",
    "others": "someone else",
    "rare": "rarely mine (see the note)",
    "nobody": "-",
}

HEAD = """# How work moves through {tracker} here

GENERATED from `{src}` by `process-skill.py`. Edit the JSON and re-run; edits made here are lost.

**Never infer a status's meaning from its name or its position on the board.** A column that
sits between two testing columns says nothing about who acts in it. An agent once read a
product-review column as a sign-off step, because of where it sat, and reported the guess as a
fact. The table below is the team's own answer.

If a status is not listed below, say so instead of guessing.
"""


def render(data: dict, src: str) -> str:
    skill = data["skill"]
    people = {k: v for k, v in data["people"].items() if not k.startswith("_")}
    me = next((p["short"] for p in people.values() if p.get("is_me")), "the user")
    out = ["---", f"name: {skill['name']}", "description: >-"]
    out += [f"  {line}" for line in skill["description"].split("\n")]
    out += ["---", "", HEAD.format(tracker=skill.get("tracker", "the tracker"), src=src)]

    out.append("## Who is who\n")
    for pid, p in people.items():
        mark = " <- **this is the user**" if p.get("is_me") else ""
        gh = f" · github `{p['github']}`" if p.get("github") else ""
        call = f"\n  <br>**Call them:** {p['call']}" if p.get("call") else ""
        out.append(f"- **{p['short']}** ({', '.join(p.get('aliases', []))}){gh} — {p['role']}{mark}\n"
                   f"  <br>tracker id `{pid}`{call}")
    out.append("\nMatch people by **id**, never by spelling: the same person has different "
               "spellings in the tracker, chat and GitHub. **When you write a name, use the bold "
               "short form.** Aliases are for recognising a person, not for addressing them, and "
               "never translate one into another name.\n")

    out.append("## How the team works\n")
    for key, c in data.get("conventions", {}).items():
        if key.startswith("_"):
            continue
        body = c["means"] if isinstance(c, dict) else c
        marker = f" (`{c['marker']}`)" if isinstance(c, dict) and c.get("marker") else ""
        out.append(f"- **{key.replace('_', ' ')}**{marker}: {body}")
        if isinstance(c, dict) and c.get("note"):
            out.append(f"  <br>{c['note']}")
    out.append("")

    for tid, team in data["teams"].items():
        if not team.get("watched"):
            out.append(f"## Team {team['name']} — NOT watched\n\n`{tid}`. {team.get('note', '')}\n")
            continue
        out.append(f"## Team {team['name']} — the board (`{tid}`)\n")
        if team.get("projects"):
            out.append("Projects: " + ", ".join(team["projects"]) + "\n")
        out.append("| status | ball | who moves it on | what it means |")
        out.append("|---|---|---|---|")
        for name, st in team["statuses"].items():
            owner = st.get("owner", "")
            owner = people[owner]["short"] if owner in people else (
                "the assignee" if owner == "assignee" else owner)
            flags = []
            if st.get("next"):
                flags.append(f"goes to `{st['next']}`")
            elif "next" in st:  # an explicit null: the team has not said
                flags.append("**where it goes next is NOT confirmed: ask**")
            if st.get("autofix"):
                flags.append(f"autofix -> `{st['autofix_next']}`")
            if st.get("active") is False:
                flags.append("not in use")
            means = st["means"] + ("  _(" + " · ".join(flags) + ")_" if flags else "")
            if st.get("rare_note"):
                means += "  _" + st["rare_note"] + "_"
            out.append(f"| `{name}` | {BALL.get(st.get('ball', ''), '?')} | {owner or '-'} | {means} |")
        mine = [n for n, s in team["statuses"].items() if s.get("ball") in ("me", "me_always")]
        out.append(f"\n**The ball is with {me} in:** " + ", ".join(f"`{n}`" for n in mine) + ".")
        out.append(f"\nEverything else is someone else's move: {me} watches, and does not act.\n")

    out.append("## Reading the board\n")
    out.append("- A pile-up in a column means the person who owns THAT column is the constraint. "
               "Look up the owner above before estimating anything.")
    auto = sorted({n for t in data["teams"].values() for n, s in t.get("statuses", {}).items()
                   if s.get("autofix")})
    if auto:
        out.append("- Only " + ", ".join(f"`{n}`" for n in auto)
                   + " make the tooling act by itself (autofix).")
    return "\n".join(out) + "\n"


def main(argv: list) -> int:
    ap = argparse.ArgumentParser(description="process.json -> SKILL.md")
    ap.add_argument("src", nargs="?", default=str(Path(__file__).resolve().parent / "process.json"))
    ap.add_argument("--out", help="write here instead of stdout")
    a = ap.parse_args(argv)
    src = Path(a.src).expanduser()
    try:
        text = render(json.loads(src.read_text(encoding="utf-8")), src.name)
    except (OSError, ValueError, KeyError) as exc:
        print(f"process-skill: cannot render {src}: {exc!r}", file=sys.stderr)
        return 1
    if not a.out:
        sys.stdout.write(text)
        return 0
    out = Path(a.out).expanduser()
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(text, encoding="utf-8")
    print(f"wrote {out} ({len(text)} chars)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
