#!/usr/bin/env bash
# Nightly: verify the default branch in a scratch worktree (a red branch becomes the top item), then run the
# repo's slow checks (NIGHTLY: property, fuzz, mutation, end-to-end); a failure becomes a bug item.
#   nightly.sh <repo>
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
load_repo "${1:?usage: nightly.sh <repo>}"
lock_app 3600 || die "$REPO stayed busy for an hour; skipping tonight"
cd "$REPO_DIR" || die "no repo at $REPO_DIR"
start=$BASE_BRANCH
if git remote get-url origin >/dev/null 2>&1; then git fetch -q origin "$BASE_BRANCH" && start=origin/$BASE_BRANCH; fi
sha=$(git rev-parse --short "$start")
wt=$(mktemp -d)
git worktree add -q --detach "$wt" "$start" || die "worktree failed"
trap 'git -C "$REPO_DIR" worktree remove --force "$wt"; rm -rf "$DATA/locks/$REPO"' EXIT
log=$DATA/nightly-$REPO-$(date +%F).log
# open_from <key>: true when an open item came from this kind of check (one red item at a time, not one per night).
open_from() { awk -v k="  - from: $1:" '/^- \[/ { open = /^- \[ \]/ } open && index($0, k) == 1 { f = 1 } END { exit !f }' "$QUEUE"; }
check() {  # check <key> <type> <label> <command>
  local rc=0
  (cd "$wt" && timeout --kill-after=30s "${VERIFY_TIMEOUT:-15m}" bash -c "$4") > "$log.$1" 2>&1 || rc=$?
  echo "$3: exit $rc"
  [ "$rc" = 0 ] && return
  open_from "$1" && { echo "  an open $1 item already exists"; return; }
  { echo "$3 fails on $BASE_BRANCH at $sha (exit $rc). Last 120 lines of output:"; echo; tail -n 120 "$log.$1"; } |
    triage_new "$1:$sha" "$2"
}
if [ -n "${SETUP:-}" ] && ! (cd "$wt" && bash -c "$SETUP") > "$log.setup" 2>&1; then
  echo "SETUP failed on $BASE_BRANCH at $sha; skipping tonight's checks (see $log.setup)"
  notify "$REPO nightly: SETUP failed on $BASE_BRANCH at $sha, checks skipped. Log: $log.setup"
  exit 1
fi
check red red "The verifier" "$VERIFY"
[ -n "${NIGHTLY:-}" ] && check nightly bug "The nightly checks" "$NIGHTLY"
exit 0
