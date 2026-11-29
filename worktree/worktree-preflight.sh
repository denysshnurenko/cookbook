#!/usr/bin/env zsh
# harness worktree-preflight: what would be LOST if this worktree were destroyed right now.
#
# Called by both destroyers — worktree-rm.sh (⌘⌥⇧T) and worktree-archive.sh (the skill) — because
# they are independent paths and a check living in only one of them protects only half the ways
# a worktree dies. Prints findings to stderr; exits 1 when something blocks, 0 when clear.
#
# Why it exists: the destroyers ran `git worktree remove --force`, `git branch -D` and `docker
# rm -f` with no check at all. Uncommitted work, unpushed commits and an unmerged branch all went
# without a question — the safety lived in the PROCEDURE around the scripts (the cookbook told the
# agent to check `git status --porcelain` first), which means it protected exactly the callers who
# remembered to read it. On 2026-08-28 ten dev servers were found still running four days after
# their shells died, which is the same class: nothing verified the worktree was quiet.
#
# It checks only what cannot be recovered afterwards. Ticket status is deliberately NOT here: a
# worktree on an unfinished ticket is a normal thing to archive, so it would be a nag, not a guard.
#
# usage: worktree-preflight.sh <worktree-path>              → exit 0 clear, 1 blocked
#        worktree-preflight.sh <worktree-path> --list-jobs → print the job pids, exit 0
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

in="${1:?usage: worktree-preflight.sh <worktree-path>}"
wt="$(cd "$in" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)" \
  || { print -u2 "🚫 not a git worktree: $in"; exit 1 }
blocked=0

# 1. Uncommitted changes — the one loss nothing can undo.
dirty="$(git -C "$wt" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
(( dirty > 0 )) && { print -u2 "🚫 $dirty uncommitted change(s)"; blocked=1 }

# 2. Commits that exist nowhere else. A branch with NO upstream has never been pushed, so every
# commit it carries is local — `@{u}` fails there, which is why the no-upstream case is separate
# rather than folded into the same rev-list.
branch="$(git -C "$wt" symbolic-ref --short -q HEAD || echo '')"
if [[ -n "$branch" ]]; then
  if git -C "$wt" rev-parse --verify -q "@{u}" >/dev/null 2>&1; then
    ahead="$(git -C "$wt" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
    (( ahead > 0 )) && { print -u2 "🚫 $ahead commit(s) not pushed to ${branch}'s upstream"; blocked=1 }
  else
    base="$(git -C "$wt" rev-parse --verify -q origin/master >/dev/null 2>&1 && echo origin/master || echo origin/dev)"
    only="$(git -C "$wt" rev-list --count "$base..HEAD" 2>/dev/null || echo 0)"
    (( only > 0 )) && { print -u2 "🚫 branch '$branch' was never pushed — $only commit(s) exist only here"; blocked=1 }
  fi
fi

# 3. Long-running JOBS in the worktree — dev servers, watchers, test runners. Filtered, and the
# filter is the whole value: an unfiltered cwd match reports the session's own claude, its fish,
# agtermctl, st-watch, caffeinate and a stray `sleep`, i.e. eight lines of noise that teach you to
# skip the warning. Worse, archive.sh KILLS this list — unfiltered it would kill the user's claude.
# Residents of a healthy worktree are excluded; anything else is a job that should be stopped
# deliberately, not have its directory deleted underneath it.
#
# Two things are excluded before the name filter is even consulted, because neither is a job and
# both made the guard block on ITSELF:
#
#   - This run's own ancestry. ⌘⌥⇧T opens worktree-rm.sh INSIDE an overlay whose cwd is the
#     worktree, so its wrapper shells (`-sh -c ( eval "$AGTERM_OVL_CMD" )`) sit in the lsof set —
#     and `$$` alone excludes only this script. Reported, they read as blockers; killed by
#     archive.sh, they are the teardown killing itself half-way through.
#   - A pid whose args come back EMPTY. lsof snapshots pids, then `ps` runs a moment later; a
#     short-lived child (this pipeline's own lsof/awk/sort, or any command an agent session just
#     ran here) is already gone. The name filter is a `case` over $args, and an empty string
#     matches no pattern, so every such pid fell through as a blocker with a blank command line —
#     the `pid 83461 still running here:` lines with nothing after the colon.
typeset -gA _wt_self
_p=$$
while [[ -n "$_p" && "$_p" != 0 && "$_p" != 1 ]]; do
  _wt_self[$_p]=1
  _p="$(ps -p "$_p" -o ppid= 2>/dev/null | tr -d ' ')"
done

_wt_pg="$(ps -o pgid= -p $$ 2>/dev/null | tr -d ' ')"

worktree_jobs() {
  lsof -d cwd -Fpn 2>/dev/null | awk -v w="${1:A}/" '
    /^p/ { pid = substr($0,2) }
    /^n/ { d = substr($0,2); if (d == substr(w,1,length(w)-1) || index(d, w) == 1) print pid }
  ' | sort -u | while read -r pid; do
    [[ -z "$pid" || -n "${_wt_self[$pid]:-}" ]] && continue
    args="$(ps -p "$pid" -o args= 2>/dev/null)"
    [[ -z "$args" ]] && continue
    # A SIBLING IN THIS RUN'S OWN PIPELINE (2026-11-10: `… cleanup | tail -40` stopped on its own `tail`): its
    # parent is one of our ancestors AND it is in our process group. The group keeps a fish `pnpm dev &` job of the
    # calling shell blocking (its own group); an earlier tool call's job hangs off that call's shell, which is not our
    # ancestor. The claude check is a backstop for claude's direct children the name list below may miss.
    _pp="$(ps -p "$pid" -o ppid= 2>/dev/null | tr -d ' ')"
    if [[ -n "$_pp" && -n "${_wt_self[$_pp]:-}" && "$(ps -p "$pid" -o pgid= 2>/dev/null | tr -d ' ')" == "$_wt_pg" ]]; then
      # the executable's name, not its args: an agent's Bash shell is `zsh -c source ~/.claude/shell-snapshots/…`
      [[ "$(ps -p "$_pp" -o comm= 2>/dev/null)" == (*/|)claude ]] || continue
    fi
    case "$args" in
      *claude*|-fish|*/fish*|*zsh*|*bash*|*agtermctl*|*caffeinate*|*"sleep "*|*.claude/plugins/*) continue ;;
      # harness's own residents. window-tint.py is the one that bit: a SINGLETON
      # watcher whose cwd is whichever session started it, so whenever that was a
      # worktree session, ⌘⌥⇧T refused to tear it down — "pid N still running
      # here: …/Python …/window-tint.py watch". st-watch and the overlay helpers
      # only escaped because they run as zsh/sh and matched the shell patterns
      # above; matching the path covers every harness watcher, present and future.
      *.config/harness/*) continue ;;
      # An agent session's MCP and LSP servers. They are the session's machinery, hold no state,
      # and come back on its next start — nothing is lost by removing the worktree under one.
      # Matched by NAME rather than by "is a descendant of claude", which was tried and is wrong:
      # a dev server the agent starts in the background is equally a child of claude, and hiding
      # THAT is the 2026-08-28 bug this check exists for. `.claude/plugins/*` above already covers
      # a plugin-path server; these are the npx-launched ones, which walk straight past it —
      # `npm exec @playwright/mcp@latest` plus its
      # `~/.npm/_npx/<hash>/node_modules/.bin/playwright-mcp` child, `mongodb-mcp-server` the same
      # way, and OMC's `typescript-language-server --stdio`. Verified against the live tree: no
      # real job (pnpm dev servers, `node --enable-source-maps`, cloud_sql_proxy) contains either
      # word. An ORPHANED one, whose session already died, is excluded too — it is a leftover, but
      # a harmless one, and refusing a teardown over it only teaches you to skip the warning.
      #
      # `*tsserver*` joined 2026-09-24: the TypeScript language server does its work in
      # `node …/typescript/lib/tsserver.js` children — plus `typingsInstaller.js` — whose command
      # lines carry neither word above, so three of them blocked a clean teardown and a session
      # had to kill its own LSP by hand before ⌘⇧E 🧹 would go through.
      *mcp*|*language-server*|*tsserver*|*typingsInstaller*) continue ;;
      # A fetch is seconds long and loses nothing (2026-10-29: the prompt hook's fetch in the
      # worktree refused three Done teardowns; fetch.sh now runs in the main checkout anyway).
      *"git fetch"*|*git-remote-http*|*index-pack*) continue ;;
      # A macOS app is never a worktree's job, only a process that inherited its cwd. OrbStack's
      # VM manager (`OrbStack Helper vmgr -handoff`) takes the cwd of whatever shell first woke
      # Docker — a worktree's `dev:up` on 2026-09-28 — and kept it, so it blocked that
      # worktree's teardown four days later. Worse under --force: archive kills this list, and
      # killing it takes Docker down for every worktree on the machine.
      /Applications/*) continue ;;
    esac
    print -r -- "$pid"
  done
}

if [[ "${2:-}" == --list-jobs || "${1:-}" == --list-jobs ]]; then
  worktree_jobs "$wt"; exit 0
fi

for pid in ${(f)"$(worktree_jobs "$wt")"}; do
  [[ -z "$pid" ]] && continue
  print -u2 "🚫 pid $pid still running here: $(ps -p $pid -o args= 2>/dev/null | sed 's|/Users/[^/]*|~|' | cut -c1-58)"
  blocked=1
done

# 4. An overlay open on this worktree's session — revdiff with unsaved annotations is the case
# that hurts, and it is invisible from the filesystem.
#
# EXCEPT the overlay we are ourselves running in. ⌘⌥⇧T is `agtermctl session overlay open
# worktree-rm.sh --cwd "$AGT_SESSION_PWD"` (keymap.conf), i.e. the destroyer is an overlay on the
# very session it is about to tear down — so this check found its own and ⌘⌥⇧T could never once
# succeed. An overlay child carries AGTERM_OVL_CMD and the AGTERM_SESSION_ID of its session, and
# never AGTERM_PANE; skip exactly that session id, so a SECOND overlay (a real revdiff) on the same
# session still blocks.
own=""
[[ -n "${AGTERM_OVL_CMD:-}" ]] && own="${AGTERM_SESSION_ID:-}"
sess="$({ [[ -f "$HOME/.config/harness/dispatcher/agterm_tree.py" ]] && /usr/bin/python3 "$HOME/.config/harness/dispatcher/agterm_tree.py" || agtermctl tree --json; } 2>/dev/null | jq -r --arg w "$wt" --arg own "$own" '
  .result.tree.workspaces[].sessions[]
  | select(.cwd == $w)
  | select(.overlay != false and .overlay != null)
  | select($own == "" or (.id | ascii_downcase) != ($own | ascii_downcase))
  | .name' 2>/dev/null)"
[[ -n "$sess" ]] && { print -u2 "🚫 an overlay is open in session '$sess' (revdiff? unsaved annotations)"; blocked=1 }

# 5. The session switched to ANOTHER branch with work that is not in master (2026-10-29, #43: the
# epic layers #1422–#1424 had switched to a branch already merged and the teardown flagged it
# anyway). A drifted branch with nothing unique is deleted by worktree-rm without a word.
orig="$(cat "$(git -C "$wt" rev-parse --git-dir 2>/dev/null)/harness-original-branch" 2>/dev/null)"
base="$(git -C "$wt" rev-parse --verify -q origin/master >/dev/null 2>&1 && echo origin/master || echo origin/dev)"
if [[ -n "$orig" && -n "$branch" && "$branch" != "$orig" && "$branch" != master && "$branch" != dev ]]; then
  uniq="$(git -C "$wt" rev-list --count "$base..$branch" 2>/dev/null || echo 0)"
  (( uniq > 0 )) && { print -u2 "🚫 the session switched to branch '$branch' (created for '$orig'): $uniq commit(s) not in $base"; blocked=1 }
fi

# 6. An open (unmerged) pull request from this worktree's branch — the work has not landed.
# A failed lookup (no gh, no network) says so and does not block.
bs=(${orig:-$branch} $branch)
for b in ${(u)bs}; do
  [[ -z "$b" || "$b" == master || "$b" == dev ]] && continue
  if prs="$(cd "$wt" && gh pr list --head "$b" --state open --json number,title \
              --jq '.[] | "#\(.number) \(.title)"' 2>/dev/null)"; then
    for pr in ${(f)prs}; do print -u2 "🚫 open pull request from '$b': ${pr[1,70]}"; blocked=1; done
  else
    print -u2 "⚠️  could not check open pull requests for '$b' (gh failed) — not blocking"
  fi
done

# 7. Open asks of this session (.harness/asks.md, asks.py): a question he has not answered goes with
# the worktree. The watcher's own items (review:, pr:, dott:, slack:, draft: keys) close with their
# source and are only listed.
if [[ -f "$wt/.harness/asks.md" ]]; then
  while IFS= read -r line; do
    body="${${line#- \[ \] }%% <!--*}"
    if [[ "$line" == *"<!-- key:"(review|pr|dott|slack|draft):* ]]; then
      print -u2 "ℹ️  open watcher item (closes by itself): ${body[1,70]}"
    else
      print -u2 "🚫 open ask: ${body[1,80]}"; blocked=1
    fi
  done < <(grep -E '^- \[ \] ' "$wt/.harness/asks.md" 2>/dev/null)
fi

# 8. A scheduled job (Claude Code's CronCreate) the session set and never deleted, still to fire: it lives in the
# session's claude process, so the teardown that closes the session takes it along. A follow-up check planned for
# 48 h later (error counts after a release) was lost this way. Read from the session transcripts of this path (last
# 7 days): a one-shot whose fire time is after the transcript's last row, or a recurring one under its 7-day expiry.
crons="$(/usr/bin/python3 -I - "$wt" <<'PY' 2>/dev/null
import json, re, sys, time
from datetime import datetime
from pathlib import Path
d = Path.home() / ".claude" / "projects" / re.sub(r"[^A-Za-z0-9]", "-", sys.argv[1])
now = time.time()
def ep(ts):
    try:
        return datetime.fromisoformat(str(ts).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return 0.0
for f in d.glob("*.jsonl") if d.is_dir() else []:
    if now - f.stat().st_mtime > 7 * 86400:
        continue
    made, res, gone, last = {}, {}, set(), 0.0
    for line in f.open(encoding="utf-8", errors="replace"):
        try:
            r = json.loads(line)
        except ValueError:
            continue
        t = ep(r.get("timestamp"))
        last = max(last, t)
        c = (r.get("message") or {}).get("content")
        for b in c if isinstance(c, list) else []:
            if not isinstance(b, dict):
                continue
            if b.get("type") == "tool_use" and b.get("name") == "CronCreate":
                made[b.get("id")] = (t, b.get("input") or {})
            elif b.get("type") == "tool_use" and b.get("name") == "CronDelete":
                gone.add(str((b.get("input") or {}).get("id") or ""))
            elif b.get("type") == "tool_result" and b.get("tool_use_id") in made and isinstance(r.get("toolUseResult"), dict):
                res[b["tool_use_id"]] = r["toolUseResult"]
    for k, (t, i) in made.items():
        x = res.get(k) or {}
        if not x.get("id") or str(x["id"]) in gone or x.get("durable") or i.get("durable"):   # durable survives
            continue
        due = now - t < 7 * 86400 if x.get("recurring", i.get("recurring", True)) \
            else float(x.get("nextFireAt") or 0) / 1000 > last
        if due:
            print(f"{x.get('humanSchedule') or i.get('cron')}: {' '.join(str(i.get('prompt') or '').split())[:60]}")
PY
)"
for c in ${(f)crons}; do
  print -r -u2 "🚫 cron $c — goes away with the session: wait for it, move it into .harness/, or ask"; blocked=1
done

(( blocked )) && { print -u2 "   → nothing was touched. Re-run with --force to destroy anyway."; exit 1 }
exit 0
