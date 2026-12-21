#!/usr/bin/env zsh
# harness worktree-new: create a git worktree (sibling dir) + open an agterm
# session in it, then auto-configure it (worktree-setup.sh) inside that session.
# Runs in an agterm overlay; prompts for the branch name and the base.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

# Optional defaults, so another flow can hand this one a proposal instead of duplicating it
# (the task picker does: it knows the ticket, this script knows how to make a worktree).
#   --branch <name>   prefill the branch prompt
#   --base <ref>      prefill the base prompt
#   WORKTREE_NO_SELECT=1  create the session without selecting it (the watcher's auto-take)
#   WORKTREE_YES=1    take both defaults without asking (a flow that opens several at once —
#                     the epic's layers — already settled the names with the user)
#   WORKTREE_ST_NAME=<name>  the Solidtime task to create for a branch with no ticket number
#                     (an epic's coordinator, `epic/<slug>`: «Epic: Email»)
#   WORKTREE_SESSION_NAME=<name>  the sidebar name of the new session (default: the branch slug);
#                     the worktree directory and the remote-control name keep the slug
#   WORKTREE_SESSION_PARENT=<session id>  open the new session as an agterm COMPANION of this one
#                     (`session new --parent`: nested under it, moves and closes with it; an epic's
#                     layers under their coordinator). Takes no workspace; AFTER then orders siblings.
#   WORKTREE_SESSION_AFTER=<session id>  place the new session right after this one in the
#                     sidebar (an epic's layer under its coordinator); unset = wherever agterm
#                     appends it, the watcher reorders later
#   WORKTREE_CLAUDE_MODEL=<model>  start claude on this model (`--model`), e.g. opus for an epic's
#                     layers; unset = the account's default from ~/.claude/settings.json
#   WORKTREE_CLAUDE_EFFORT=<low|medium|high|xhigh|max>  start claude with `--effort`; unset =
#                     the model's effortLevel from ~/.claude/settings.json
#   WORKTREE_PRODUCT=<engage|jetstream>  handed to worktree-setup.sh, which then runs the
#                     product's stage 2 (`pnpm setup:eg|jet`: env sync + API build + migrations)
# Both stay EDITABLE on purpose: a branch name generated from a ticket title is a guess, and
# it outlives the guess as a directory, a session name and a remote ref.
branch_default=""; base_default=""
while (( $# )); do
  case "$1" in
    --branch) branch_default="${2:-}"; shift 2 ;;
    --base)   base_default="${2:-}";   shift 2 ;;
    *) print "🚫 unknown argument: $1"; sleep 3; exit 1 ;;
  esac
done

root="$(git -C "${AGT_SESSION_PWD:-$PWD}" rev-parse --show-toplevel 2>/dev/null)" \
  || { print "🚫 not a git repo (open this from a repo session)"; sleep 3; exit 1; }
cd "$root"

# anchor on the main checkout (a worktree of a worktree is confusing)
main="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
[[ -n "$main" ]] && { root="$main"; cd "$root"; }
repo="${root:t}"
current="$(git symbolic-ref --short -q HEAD || echo master)"

print "🌱  new worktree in ${repo}\n"
if [[ -n "$branch_default" ]]; then
  print -n "👉  branch name [${branch_default}]: "
else
  print -n "👉  branch name: "
fi
if [[ -n "${WORKTREE_YES:-}" && -n "$branch_default" ]]; then branch=""; print; else read -r branch; fi
branch="${branch:-$branch_default}"
[[ -n "$branch" ]] || { print "🙅 cancelled."; sleep 1; exit 1; }
slug="${branch//\//-}"
# Short Remote Control name (ticket first). RC itself is already on for every session
# via remoteControlAtStartup; the flag only NAMES it. The agterm sidebar keeps $slug.
rcname="$("$HOME/.config/harness/rc-name.sh" "$slug")"
[[ -n "$rcname" ]] || rcname="$slug"   # helper missing → the old long name, never an empty one
wt="${root:h}/${repo}.worktrees/${slug}"

base_fallback="${base_default:-master}"
print -n "🌳  base branch [${base_fallback}]  ('.' = current '${current}'): "
if [[ -n "${WORKTREE_YES:-}" ]]; then base_in=""; print; else read -r base_in; fi
base="${base_in:-$base_fallback}"
[[ "$base" == "." || "$base" == "HEAD" ]] && base="$current"

if [[ -e "$wt" ]]; then print "\n💥 already exists: $wt"; sleep 3; exit 1; fi
if git show-ref --verify --quiet "refs/heads/$branch"; then print "\n💥 branch already exists: $branch"; sleep 3; exit 1; fi

# resolve the start point: current branch → local (keeps unpushed work);
# otherwise fetch origin/<base> and branch off it (fresh), else off local <base>.
if [[ "$base" == "$current" ]]; then
  start="$base"
  print "\n🌿 git worktree add  (-b ${branch} off local ${base})"
else
  print "\n📡 git fetch origin ${base}…"
  git fetch --quiet origin "$base" 2>/dev/null || print "   (fetch failed — using what's local)"
  # Sweep ghost branches while we are here: local, remote gone, checked out nowhere. This is
  # the moment they get noticed for free — see worktree-prune-ghosts.sh for the rule.
  "$HOME/.config/harness/worktree-prune-ghosts.sh" "$root" 2>/dev/null | grep -v "no ghost" || true
  if git show-ref --verify --quiet "refs/remotes/origin/$base"; then start="origin/$base"; else start="$base"; fi
  print "🌿 git worktree add  (-b ${branch} off ${start})"
fi

if ! git worktree add "$wt" -b "$branch" "$start"; then
  print "\n💥 worktree add failed (does base '${base}' exist?)"; sleep 3; exit 1
fi

# remember the ORIGINAL branch this worktree was created for, in the worktree's
# own git admin dir (not the working tree — keeps it out of `git status`, and
# git deletes it automatically on `git worktree remove`). worktree-rm.sh reads
# this back so branch cleanup targets the right branch even if HEAD later
# drifts to something else inside this worktree.
gitdir="$(git -C "$wt" rev-parse --git-dir 2>/dev/null)"
[[ -n "$gitdir" ]] && print -r -- "$branch" > "$gitdir/harness-original-branch"

# pre-seed the solidtime task binding from the branch's ticket id (silent, best-effort)
"$HOME/.config/harness/solidtime/st" resolve --cwd "$wt" >/dev/null 2>&1 || true

# §F semi-auto-create (design §C): ticket has NO solidtime task yet → offer to create
# it right here, before provisioning (this overlay is interactive). Declining is safe:
# the cmd+s picker offers the same creation later, with full project/title editing.
prop="$("$HOME/.config/harness/solidtime/st" propose --cwd "$wt" ${WORKTREE_ST_NAME:+--name "$WORKTREE_ST_NAME"} --json 2>/dev/null)"
if [[ "$(jq -r '.propose // false' <<<"$prop" 2>/dev/null)" == "true" ]]; then
  tname="$(jq -r '.name' <<<"$prop")"
  pname="$(jq -r '.projects[0].name' <<<"$prop")"
  pid="$(jq -r '.projects[0].id' <<<"$prop")"
  print ""
  # WORKTREE_YES answers this one too (2026-10-08: the epic's layers stopped on it after
  # skipping the two prompts above — the one answer he gave covered the whole flow).
  if [[ -n "${WORKTREE_YES:-}" ]] && print "⏱ no solidtime task for this ticket — creating '${tname}' in ${pname}" \
     || read -q "yn?⏱ no solidtime task for this ticket — create '${tname}' in ${pname}? [y/N] "; then
    print ""
    created="$("$HOME/.config/harness/solidtime/st" create-task "$tname" --project "$pid" --json 2>/dev/null)"
    tid="$(jq -r '.id // empty' <<<"$created" 2>/dev/null)"
    if [[ -n "$tid" ]]; then
      "$HOME/.config/harness/solidtime/st" bind "$tid" --cwd "$wt" >/dev/null 2>&1
      print "⏱ solidtime: bound → ${tname}"
    else
      print "⏱ solidtime: create failed — cmd+s in the session will offer it again"
    fi
  else
    print "\n⏱ skipped — cmd+s in the new session offers it again"
  fi
fi

# start the timer on the new ticket right away (worktree creation IS work on it) —
# unless a sticky meeting-like task is running; the watcher keeps following focus after
# A session created in the background (WORKTREE_NO_SELECT: the night autotake, epic layers) is
# not work yet: nobody is looking at it. Its timer starts when he focuses it, through the watcher.
# 2026-10-29: the 03:36 autotake started #2381 over an idle timer and logged 11h of nobody.
tid="$(cat "$gitdir/harness-solidtime-task" 2>/dev/null)"
if [[ -n "$tid" && -z "${WORKTREE_NO_SELECT:-}" ]]; then
  "$HOME/.config/harness/solidtime/st" start "$tid" --unless-sticky 2>/dev/null | tail -1
fi

# .ralphex is untracked (git-ignored), so `git worktree add` never brings it along —
# copy it over so ralphex's config is available in the new worktree. Skip progress/
# (historical plan logs, not needed per-worktree and just grows over time).
if [[ -d "$root/.ralphex" ]]; then
  cp -R "$root/.ralphex" "$wt/.ralphex"
  rm -rf "$wt/.ralphex/progress" "$wt/.ralphex/agterm-bus"
  print "📋 copied .ralphex (skipping progress/, agterm-bus/)"
fi

# .claude/settings.local.json is git-ignored too (it holds this checkout's approved
# permissions — 316 entries in hopecloud), so a fresh worktree starts with none and an
# agent there re-asks for everything. Copy, not symlink: Claude Code rewrites this file
# on every approval, and a write-temp-then-rename would replace the link with a regular
# file and silently detach the worktree from the shared one.
# NB: worktree-create.sh (the `worktree` skill's path) carries the same block — both
# entry points must stay in step.
if [[ -f "$root/.claude/settings.local.json" ]]; then
  mkdir -p "$wt/.claude"
  cp "$root/.claude/settings.local.json" "$wt/.claude/settings.local.json"
  print "🔐 copied .claude/settings.local.json"
fi

# WHICH WORKSPACE THE SESSION LANDS IN — the REPO'S, not the one I happen to be looking at.
# `--workspace active` was correct only for the hand-run path, where the shell is already inside
# the repo. The ticket picker calls this script in an overlay on whatever session is in front of
# me, so taking a ticket while reading another project filed its worktree in that project's
# workspace (user, 2026-08-28). The review and parking workspaces never count: colleagues' PR sessions
# live under the same .worktrees/ and outscored the repo's own (2026-12-21).
# Derived from live state instead of a config file: the workspace already holding the most
# sessions for this checkout IS this repo's workspace, and it needs no upkeep when a repo is
# added or a workspace renamed. A repo with no sessions anywhere has no right answer, and that
# case falls through to `active` — the old behaviour, never a failure.
# EVERY OPEN WINDOW, not the frontmost one (2026-11-15: with another window in front after a dead battery, a
# background take landed in that window): each window's tree is scored, the best workspace wins, and the session
# is created in ITS window (`--window`), since `--workspace <id>` resolves only in the window it is given.
ws="active"; win_args=()
best_n=0
for wid in $(agtermctl window list --json 2>/dev/null | jq -r '.result.windows[]? | select(.open) | .id'); do
  hit="$(agtermctl tree --json --window "$wid" 2>/dev/null | jq -r --arg m "$root" --arg w "${root}.worktrees/" \
      --arg rev "${HARNESS_REVIEW_WORKSPACE:-code review}" --arg qa "${HARNESS_QA_WS:-за колегами}" \
      --arg qaid "$(cat "$HOME/.config/harness/state/dispatcher/qa-ws.id" 2>/dev/null)" '
    [ .result.tree.workspaces[]
      | select(.name != $rev and .name != $qa and .id != $qaid)
      | { id: .id,
          n: ([ .sessions[]? | (.cwd // "")
                | select(. == $m or startswith($m + "/") or startswith($w)) ] | length) }
      | select(.n > 0) ]
    | sort_by(-.n) | .[0] // empty | "\(.n) \(.id)"' 2>/dev/null)"
  [[ -z "$hit" ]] && continue
  if (( ${hit%% *} > best_n )); then best_n=${hit%% *}; ws=${hit#* }; win_args=(--window "$wid"); fi
done

print "🪟 opening session + provisioning…"
# WORKTREE_NO_SELECT=1: the watcher's auto-take (2026-10-16) opens the session in the background —
# a take he did not press must not pull him off what he is reading.
if [[ -n "${WORKTREE_SESSION_PARENT:-}" ]]; then
  sid="$(agtermctl session new --json --parent "$WORKTREE_SESSION_PARENT" --cwd "$wt" --name "${WORKTREE_SESSION_NAME:-$slug}" ${WORKTREE_NO_SELECT:+--no-select} 2>/dev/null | jq -r '.result.id // empty')"
fi
# no parent asked, or an agterm too old for companions: an ordinary session in the workspace, as before
[[ -z "${sid:-}" ]] && sid="$(agtermctl session new --json --workspace "$ws" "${win_args[@]}" --cwd "$wt" --name "${WORKTREE_SESSION_NAME:-$slug}" ${WORKTREE_NO_SELECT:+--no-select} 2>/dev/null | jq -r '.result.id // empty')"
if [[ -n "$sid" ]]; then
  # Into place at once: agterm appends a new session at the bottom of the workspace, and a
  # watcher that reorders once a minute left an epic's layers split in two for a tick.
  [[ -n "${WORKTREE_SESSION_AFTER:-}" ]] && agtermctl session move --after "$WORKTREE_SESSION_AFTER" --target "$sid" >/dev/null 2>&1
  sleep 2   # let the new fish session finish starting before we type into it
  # provision, then drop straight into claude in the worktree (';' → claude runs
  # even if provisioning fails, so you can ask it to fix the cause on the spot).
  # --remote-control '<rcname>' names the Remote Control session (rc-name.sh: ticket
  # id first, a few meaningful words, ~30 chars), so it is readable in claude.ai/code /
  # the mobile app where a full branch slug would truncate to 'feat-dt7…'. Matches the
  # worktree skill's worktree-open-session.sh. claude.fish passes the flag through
  # and still pins --session-id to this tab's uuid.
  # WORKTREE_FIRST_PROMPT (optional) becomes claude's first prompt — a slash command that starts
  # the work in the fresh session, so the worktree does not sit waiting for someone to type.
  first=""
  [[ -n "${WORKTREE_FIRST_PROMPT:-}" ]] && first=" '${WORKTREE_FIRST_PROMPT//\'/}'"
  # …and in a background session that prompt is not him: hook.sh must not count it as presence.
  if [[ -n "$first" && -n "${WORKTREE_NO_SELECT:-}" ]]; then
    mkdir -p "$HOME/.config/harness/state/dispatcher/first-prompt" 2>/dev/null
    : > "$HOME/.config/harness/state/dispatcher/first-prompt/$sid" 2>/dev/null
  fi
  model="${WORKTREE_CLAUDE_MODEL:+ --model ${WORKTREE_CLAUDE_MODEL}}${WORKTREE_CLAUDE_EFFORT:+ --effort ${WORKTREE_CLAUDE_EFFORT}}"
  agtermctl session type "${WORKTREE_PRODUCT:+WORKTREE_PRODUCT=$WORKTREE_PRODUCT }~/.config/harness/worktree-setup.sh '${branch}'; claude --name '${slug}' --remote-control '${rcname}'${model}${first}"$'\n' --target "$sid" 2>/dev/null
  # PIN the conversation for the next launch, instead of relying on agterm's auto-capture.
  # Auto-capture records a pane's foreground only at a CLEAN quit; a reboot, a crash or a
  # power loss captures nothing, and every worktree session then comes back as a bare shell
  # (measured three times: only explicitly pinned sessions survived). The conversation id is
  # known right here: the claude wrapper binds a tab's first conversation to the tab's own
  # uuid, lowercase. `--resume` on a not-yet-created conversation is rescued by the same
  # wrapper (it creates it under that id), so pinning before claude even starts is safe.
  agtermctl session restore "claude --resume $(printf '%s' "$sid" | tr '[:upper:]' '[:lower:]') --remote-control '${rcname}'" --target "$sid" 2>/dev/null
  print "\n🎉 worktree created + session opened.\n   🧪 provisioning runs in '${slug}', then 🤖 claude starts."
else
  print "\n🎉 worktree created at:\n   $wt\n   (couldn't auto-open a session — cd there and run: worktree-setup.sh '${branch}')"
fi
sleep 2
