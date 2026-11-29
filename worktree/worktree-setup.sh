#!/usr/bin/env zsh
# harness worktree-setup: auto-configure the CURRENT worktree (cwd). Detection:
#   1. infra/worktree/setup.sh   → WORKTREE_NAME/WORKTREE_BASE_PORT
#   2. minimal fallback: symlink real .env* from the main checkout + install deps
# Runs inside the new worktree's session (cwd = the worktree).
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

wt="$(git rev-parse --show-toplevel 2>/dev/null)" || { print "not a git repo"; exit 1; }
cd "$wt"
branch="${1:-$(git symbolic-ref --short -q HEAD)}"
main="$(git worktree list --porcelain | awk '/^worktree /{print $2; exit}')"
base_port="${WORKTREE_BASE_PORT:-9000}"

# A fresh worktree is a fresh Claude Code "project", and a project starts with every claude.ai
# connector on. Disabling one is a PER-PROJECT flag (measured 2026-09-03 — there is no global
# one that spares Remote Control), so it has to be written before the first session, and this
# runs on the same command line as `claude`, just ahead of it. Best-effort and silent on
# failure: a worktree must still come up if the config cannot be written.
/usr/bin/python3 "$HOME/.config/harness/dispatcher/mcp-off.py" --path "$wt" 2>/dev/null

# apps to skip during `env sync` (e.g. ones whose Secret Manager you can't access
# but don't run locally). One app name per line in this file; '#' comments ok.
# Requires the CLI's --exclude/HCC_ENV_SYNC_EXCLUDE support (feat/cli-env-sync-exclude).
if [[ -f "$HOME/.config/harness/env-skip" ]]; then
  export HCC_ENV_SYNC_EXCLUDE="$(grep -vE '^[[:space:]]*#' "$HOME/.config/harness/env-skip" | tr '\n' ' ')"
  if [[ -n "${HCC_ENV_SYNC_EXCLUDE// }" ]]; then
    print "⏭️  env sync will skip: $HCC_ENV_SYNC_EXCLUDE"
    # the skip only works if this worktree's CLI actually reads the env var
    # (added in PR #948). A worktree branched off an older base silently ignores
    # it and env sync will still try — and fail on — those apps. Warn loudly.
    cli_sync="$wt/apps/cli/src/modules/env/sync.ts"
    if [[ -f "$cli_sync" ]] && ! grep -q 'HCC_ENV_SYNC_EXCLUDE' "$cli_sync"; then
      print "⚠️   …but THIS worktree's CLI predates the skip feature (PR #948),"
      print "     so env sync will still try those apps and may die on IAM."
      print "     → rebase onto master first:  git fetch origin master && git rebase origin/master"
    fi
    print ""
  fi
fi

print "🧪 configuring worktree"
print "   📂 path:   $wt"
print "   🌿 branch: $branch"
print "   🏠 main:   $main\n"

# THE WORKSPACE NAME IS THE ONE THE WORKTREE WAS BORN WITH, never the current branch: it keys the
# DB container, the Caddy fragment and every hostname (the repo's own setup says so). Passing the
# branch here re-provisioned a renamed worktree into a SECOND workspace next to the live one
# (2026-10-06: feat/dt1173 → fix/dt1173, a second DB container on another port, the token minted
# into the old DB, ~25 min and a sed by hand). The state file the repo's setup writes remembers
# the name; a re-run on a different branch keeps it and so reuses the same container and ports.
workspace="$branch"
# the repo's workspace marker, whatever the repo calls it (`.<repo>-workspace`) — any
# `.*-workspace` at the worktree root that carries WORKTREE_NAME= (2026-11-16: each repo names its own)
ws_file="$(for f in "$wt"/.*-workspace(N); do grep -q "^WORKTREE_NAME=" "$f" && { print -r -- "$f"; break; }; done)"
saved_ws="$(sed -n 's/^WORKTREE_NAME=//p' "${ws_file:-/dev/null}" 2>/dev/null | head -1)"
if [[ -n "$saved_ws" && "$saved_ws" != "$branch" ]]; then
  workspace="$saved_ws"
  print "   🏷  workspace: $workspace  (kept from ${ws_file:t}; the branch moved)"
fi

rc=0
if [[ -f "$wt/infra/worktree/setup.sh" ]]; then
  print "🛠️   infra/worktree/setup.sh\n"
  WORKTREE_NAME="$workspace" WORKTREE_BASE_PORT="$base_port" zsh "$wt/infra/worktree/setup.sh" || rc=$?
else
  print "🔗 minimal fallback: symlink real .env* + install deps\n"
  ( cd "$main" && find . -maxdepth 4 -type f -name '.env*' ! -iname '*example*' -not -path '*/node_modules/*' -print ) \
  | while IFS= read -r rel; do
      rel="${rel#./}"
      src="$main/$rel"; dst="$wt/$rel"
      mkdir -p "${dst:h}"
      if [[ -e "$dst" || -L "$dst" ]]; then print "   ⏭️  skip $rel (exists)"; else ln -s "$src" "$dst"; print "   🔗 link $rel"; fi
    done
  print ""
  if   [[ -f pnpm-lock.yaml ]];     then print "📦 pnpm install\n";  pnpm install || rc=$?
  elif [[ -f yarn.lock ]];          then print "📦 yarn\n";          yarn || rc=$?
  elif [[ -f package-lock.json ]];  then print "📦 npm ci\n";        npm ci || rc=$?
  else print "   (no lockfile — skipping install)"; fi
fi

# ── PRODUCT STAGE 2 (2026-10-13, #212) ────────────────────────────────────────────────────────
# hopecloud's infra/worktree/setup.sh deliberately provisions backoffice only (built, migrated,
# seeded) and prints «pnpm setup:jet / setup:eg» for the rest; nothing ran them, so #212's
# `e2e:up:eg` timed out on an engage schema with 0 of 91 migrations applied (8 min lost, one
# failed stack start). The product comes from the ticket's DOTT project (overview.product_env →
# WORKTREE_PRODUCT); a worktree made by hand has none and gets the old behaviour.
product="${WORKTREE_PRODUCT:-}"; product_note=""
if (( rc == 0 )) && [[ -n "$product" && -f "$wt/package.json" ]]; then
  case "$product" in engage) pscript="setup:eg" ;; jetstream) pscript="setup:jet" ;; *) pscript="" ;; esac
  if [[ -n "$pscript" ]] && grep -q "\"$pscript\"" "$wt/package.json"; then
    print "🛠️   pnpm $pscript  ($product: env sync + API build + migrations)\n"
    if ( cd "$wt" && pnpm "$pscript" ); then product_note="$product: env synced, API built, migrated (pnpm $pscript)"
    else prc=$?; rc=$prc; product_note="$product: pnpm $pscript FAILED (exit $prc) — run it by hand before any e2e-up"; fi
  else
    product_note="$product: no $pscript script in package.json — not set up"
  fi
fi

# ── VERIFY, then leave a marker (2026-09-30) ─────────────────────────────────────────────────
# Provisioning used to end on its own exit code and nothing else: nobody checked that what it
# set up actually answers, and no file said "this worktree is provisioned, with these ports" —
# so a session resumed after compaction re-ran the setup, and an agent that needed a port read
# `.env` (which the permission hook denies) instead of asking a file meant for it.
# Checks are the ones that cannot lie: the DB port from the repo's workspace state file
# accepts a connection; the lockfile's install exists. Both conditional on what the repo has,
# so the fallback path (no infra setup) still verifies what it did.
verify_ok=1
verify_notes=()
base_port_used=""; pg_port=""
ws_state="$(for f in "$wt"/.*-workspace(N); do grep -q "^WORKTREE_NAME=" "$f" && { print -r -- "$f"; break; }; done)"   # the same marker lookup as above
if [[ -f "$ws_state" ]]; then
  base_port_used="$(sed -n 's/^WORKTREE_BASE_PORT=//p' "$ws_state" | head -1)"
  # offset 5 of the port block is the workspace's PostgreSQL (infra/worktree/setup.sh)
  [[ -n "$base_port_used" ]] && pg_port=$((base_port_used + 5))
fi
# The real port is the one setup wrote to `.pg_service.conf`: when base+5 is taken, setup falls back
# to the next free port, and base+5 then answers for a NEIGHBOUR's container (2026-11-29, dt279: 9022
# was another workspace's DB, ours was 9023, and the verify said «9022 answers»).
svc_port="$(sed -n 's/^port=//p' "$wt/.pg_service.conf" 2>/dev/null | head -1)"
[[ -n "$svc_port" ]] && pg_port="$svc_port"
# a CLI config kept from an earlier provisioning still names that run's port (setup picks base+5..+9 and
# rewrites only its template port), so a seed truncates whatever DB now sits there — a neighbour's
if [[ -n "$svc_port" && -n "$base_port_used" ]]; then
  for p in {$((base_port_used + 5))..$((base_port_used + 9))}; do
    [[ "$p" != "$svc_port" ]] && grep -qE "^[[:space:]]*port:[[:space:]]*$p\$" "$wt/apps/cli/hccrc.yml" 2>/dev/null &&
      { verify_ok=0; verify_notes+=("pg port mismatch: apps/cli/hccrc.yml still says $p, the DB is on $svc_port — fix it before any seed"); }
  done
fi
if [[ -n "$pg_port" ]]; then
  if nc -z 127.0.0.1 "$pg_port" >/dev/null 2>&1; then
    verify_notes+=("pg 127.0.0.1:$pg_port answers")
  else
    verify_ok=0; verify_notes+=("pg: nothing listens on 127.0.0.1:$pg_port")
  fi
fi
if [[ -f pnpm-lock.yaml || -f yarn.lock || -f package-lock.json ]]; then
  if [[ -d "$wt/node_modules" ]]; then verify_notes+=("node_modules present")
  else verify_ok=0; verify_notes+=("node_modules missing"); fi
fi
if [[ -n "$product_note" ]]; then
  verify_notes+=("$product_note"); [[ "$product_note" == *FAILED* ]] && verify_ok=0
fi
if [[ -d "$wt/apps" ]]; then
  env_n="$(find "$wt/apps" -maxdepth 2 \( -name '.env' -o -name '.env.*' \) ! -name '*example*' 2>/dev/null | wc -l | tr -d ' ')"
  (( env_n > 0 )) && verify_notes+=("$env_n env file(s) under apps/") || verify_notes+=("no env files under apps/ yet (product env sync not run)")
fi

# The marker: `.harness/provisioned`, key=value, readable by any session in this worktree —
# ports live HERE so nobody has to open `.env` for them. `.harness/` is kept out of git through
# the repo's local `info/exclude` (shared by every worktree of the checkout, never committed),
# so the teardown preflight's `git status` does not count it as uncommitted work.
common="$(git rev-parse --git-common-dir 2>/dev/null)"
if [[ -n "$common" ]]; then
  mkdir -p "$common/info"
  grep -qx '.harness/' "$common/info/exclude" 2>/dev/null || print '.harness/' >> "$common/info/exclude"
fi
mkdir -p "$wt/.harness"
{
  print "provisioned=$(date -u +%FT%TZ)"
  print "branch=$branch"
  print "workspace=$workspace"
  print "head=$(git rev-parse --short HEAD 2>/dev/null)"
  print "main=$main"
  print "base_port=${base_port_used:-}"
  print "pg_port=${pg_port:-}"
  print "product=${product:-}"
  print "setup_exit=$rc"
  print "verify=$(( verify_ok ))"
  for n in "${verify_notes[@]}"; do print "note=$n"; done
} > "$wt/.harness/provisioned"

print ""
for n in "${verify_notes[@]}"; do print "   ✔ $n" | sed -E "s/✔ (.*(nothing listens|missing|FAILED|mismatch).*)/✘ \1/"; done
if (( rc == 0 && verify_ok )); then
  print "\n🎉 worktree ready: $wt"
  [[ -n "$base_port_used" ]] && print "   ports: base $base_port_used · pg $pg_port  (also in .harness/provisioned)"
elif (( rc == 0 )); then
  print "\n⚠️  provisioning finished but VERIFY failed — see ✘ above; .harness/provisioned records it."
  rc=1
else
  print "\n💥 worktree + DB exist, but provisioning FAILED (exit $rc) — see the error above."
  print "   Fix the cause, then re-run in this dir:  worktree-setup.sh '$branch'"
fi
exit $rc
