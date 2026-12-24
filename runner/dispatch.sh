#!/usr/bin/env bash
# Scheduler entry point (cron, Task Scheduler or `factory watch`, every 20 minutes): take in new work, then start
# one run per app that has open items and no factory branch waiting for review. Apps run in parallel, each under
# its own lock, so a long run on one app never holds up another. Exits without spending tokens otherwise.
#   dispatch.sh [app ...]      default: every app (repos/*.env and apps registered with factory init)
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"

# gh_read <what> <gh args ...>: gh's output. A failure is logged every time and notified once a day, so labelled issues
# are never ignored in silence.
gh_read() {
  local what=$1 err msg key; shift
  err=$(mktemp)
  gh "$@" 2> "$err" && { rm -f "$err"; return; }
  msg=$(head -c 300 "$err" | tr '\r\n' '  '); rm -f "$err"
  case $msg in *"alerts are disabled"*) return ;; esac  # switched off in the repo's settings: nothing to read
  echo "cannot read $what from GitHub: $msg" >&2
  key="gh-failed:$what:$(date +%F)"
  grep -qxF "$key" "$DATA/seen/$REPO.txt" || { notify "$REPO: cannot read $what from GitHub ($GH_REPO): $msg"; echo "$key" >> "$DATA/seen/$REPO.txt"; }
}

intake() {
  # Phone notes: one paragraph per note. Writing the note is the approval.
  local inbox=$DATA/inbox/$REPO.md
  # Notes left in a batch by a dispatch killed outright: queue the untriaged ones again.
  local old
  # Only batches still marked .triaging count; batches from before the marker existed are left alone.
  for old in "$DATA"/inbox/processed/????????-??????-"$REPO"/.triaging; do
    [ -f "$old" ] || continue
    local dir; dir=$(dirname "$old")
    for old in "$dir"/note-*.txt; do
      [ -f "$old" ] || continue
      grep -qxF "inbox:$(basename "$dir")/$(basename "$old")" "$DATA/seen/$REPO.txt" 2>/dev/null ||
        { cat "$old"; echo; } >> "$inbox"
      rm -f "$old"
    done
    rm -f "$dir/.triaging"
  done
  if [ -s "$inbox" ]; then
    local batch; batch=$DATA/inbox/processed/$(date +%Y%m%d-%H%M%S)-$REPO
    mkdir -p "$batch"; touch "$batch/.triaging"; mv "$inbox" "$batch/inbox.md"
    BATCH="$batch" awk -v RS= '{ f = ENVIRON["BATCH"] "/note-" NR ".txt"; print > f; close(f) }' "$batch/inbox.md"
    local notes=("$batch"/note-*.txt) i=0 n key
    # Cut off (closed terminal, kill): put back the note in flight and every later one.
    trap 'for ((; i < ${#notes[@]}; i++)); do n=${notes[i]}; [ -f "$n" ] || continue
      grep -qxF "inbox:$(basename "$batch")/$(basename "$n")" "$DATA/seen/$REPO.txt" 2>/dev/null || { cat "$n"; echo; } >> "$inbox"; rm -f "$n"; done; rm -f "$batch/.triaging"; exit 143' HUP INT TERM
    for ((i = 0; i < ${#notes[@]}; i++)); do
      n=${notes[i]}
      [ -f "$n" ] || continue
      key="inbox:$(basename "$batch")/$(basename "$n")"
      triage_new "$key" "" < "$n"
      # Triage failed: put the note back so the next dispatch tries again.
      grep -qxF "$key" "$DATA/seen/$REPO.txt" || { cat "$n"; echo; } >> "$inbox"
      rm -f "$n"
    done
    rm -f "$batch/.triaging"
    trap - HUP INT TERM
  fi
  [ -n "${GH_REPO:-}" ] || return 0
  command -v gh >/dev/null || { echo "gh is not on PATH: agent-ready issues and Dependabot alerts are not read"; return 0; }
  # Issues labelled agent-ready. Applying the label is the approval.
  gh_read "agent-ready issues" issue list -R "$GH_REPO" --label agent-ready --state open --limit 20 --json number,title,body |
    jq -c '.[]?' | while read -r is; do
      jq -r '"GitHub issue #\(.number): \(.title)\n\n\(.body)"' <<<"$is" | triage_new "issue:$(jq -r .number <<<"$is")" ""
    done
  gh_read "Dependabot alerts" api "repos/$GH_REPO/dependabot/alerts?state=open&per_page=20" |
    jq -c '.[]?' | while read -r al; do
      jq -r '"Dependabot alert #\(.number): \(.security_advisory.summary) in \(.dependency.package.name) (\(.dependency.manifest_path)). Patched in \(.security_vulnerability.first_patched_version.identifier // "no release yet")."' <<<"$al" |
        triage_new "dependabot:$(jq -r .number <<<"$al")" maintenance
    done
}

# The previous run's branch is resolved once its PR is merged or closed, or (PUSH=0) once you delete the branch.
pending_resolved() {
  local br=$1
  if [ "${PUSH:-0}" = 1 ]; then
    case $(gh pr view "$br" -R "$GH_REPO" --json state -q .state 2>/dev/null) in
      MERGED|CLOSED) return 0 ;;
      "") ;; # no PR (push or PR failed): resolved once the local branch is deleted
      *) return 1 ;;
    esac
  fi
  ! git -C "$REPO_DIR" rev-parse --verify -q "refs/heads/$br" >/dev/null
}

dispatch_one() {
  load_repo "$1"
  in_window || { echo "$REPO: outside RUN_HOURS ($RUN_HOURS)"; return; }
  [ -f "$DATA/paused/$REPO" ] && { echo "$REPO: paused ($(cat "$DATA/paused/$REPO"))"; return; }
  ge "$(spent_today)" "${DAILY_USD_CAP:-30}" && { echo "$REPO: daily cap reached"; return; }
  lock_app || { echo "$REPO: busy (a run is in progress)"; return; }
  intake
  # A run killed outright left a checkpoint: cut its branch back to the last passed item and report it for review.
  recover_killed
  if [ -f "$DATA/pending/$REPO" ]; then
    # One branch per line: every unresolved one keeps dispatch waiting.
    local br left=""
    while IFS= read -r br; do
      [ -n "$br" ] || continue
      pending_resolved "$br" || left="$left$br"$'\n'
    done < "$DATA/pending/$REPO"
    if [ -n "$left" ]; then
      printf '%s' "$left" > "$DATA/pending/$REPO"
      echo "$REPO: waiting for review of $(head -n1 <<<"$left")"; return
    fi
    rm -f "$DATA/pending/$REPO"
  fi
  [ "$(open_count)" -gt 0 ] || { echo "$REPO: no open items"; return; }
  "$here/run.sh" "$REPO"
}

repos=("$@")
[ ${#repos[@]} -gt 0 ] || mapfile -t repos < <(app_list)
for r in "${repos[@]}"; do (dispatch_one "$r") 2>&1 | sed -u "s/^/[$r] /" & done
wait
