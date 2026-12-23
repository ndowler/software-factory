#!/usr/bin/env bash
# One factory run on one repo: a fresh agent per item, the verifier decides "done", every exit has a name.
#   run.sh <app>      config: repos/<app>.env or the repo's .factory/config.env; works in $FACTORY_DATA/worktrees/<app>
#                     commits go on branch factory/<run-id>, which your checkout sees too
# Stop reasons: SUCCESS ITEM_CAP NO_WORK | INTERRUPTED NO_PROGRESS BLOCKED GUARD_PROTECTED GUARD_SCOPE BUDGET_USD
#               | AGENT_ERROR PERMISSION_DENIED VERIFY_TIMEOUT MAX_ITERS DIRTY_TREE GIT_ERROR SETUP_ERROR (these pause the repo)
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
load_repo "${1:?usage: run.sh <repo-name>}"

MAX_ITERS=${MAX_ITERS:-20}; MAX_ITEMS=${MAX_ITEMS:-10}; MAX_USD_RUN=${MAX_USD_RUN:-20}
DAILY_USD_CAP=${DAILY_USD_CAP:-30}; VERIFY_TIMEOUT=${VERIFY_TIMEOUT:-15m}; PUSH=${PUSH:-0}
PROTECT=${PROTECT:-$VERIFY}; PROTECT_EXISTING=${PROTECT_EXISTING:-tests/}
lock_app || { echo "$REPO: another run holds $DATA/locks/$REPO"; exit 0; }

RUN=$(date +%Y%m%d-%H%M%S)-$REPO
RUN_DIR=$DATA/runs/$RUN
mkdir -p "$RUN_DIR"
exec > >(tee -a "$RUN_DIR/run.log") 2>&1

recover_killed

spent=0 iters=0 done_items=0 stalls=0 in_item=0 base_sha="" cur_id="" cur_block="" t_run=$SECONDS

# ckpt [extra]: the open item's spend so far (plus an attempt about to start), kept where a SIGKILL cannot lose it.
ckpt() { mkdir -p "$DATA/inflight"; add "$(add "$item_impl" "$item_verify")" "${1:-0}" > "$DATA/inflight/$RUN"; }

record_item() {
  in_item=0
  log_row --arg ts "$(date -Is)" --arg run "$RUN" --arg repo "$REPO" --arg item "$cur_id" --arg type "$type" \
    --arg title "$title" --arg model "$model" --arg effort "$effort" --arg outcome "$1" \
    --argjson attempts "$attempts" --argjson impl "$item_impl" --argjson verify "$item_verify" \
    --argjson dur "$((SECONDS - t_item))" --argjson verify_s "$verify_s" --arg verify_ok "$verify_ok" \
    --arg review "$verdict" --arg fixes "$fixes" --arg sessions "$sessions" \
    '{kind: "item", ts: $ts, run: $run, repo: $repo, item: $item, type: $type, title: $title, model: $model,
      effort: $effort, outcome: $outcome, attempts: $attempts, impl_cost_usd: $impl, verify_cost_usd: $verify,
      cost_usd: ($impl + $verify), duration_s: $dur, verify_s: $verify_s, verify_ok: ($verify_ok == "1"),
      review: $review, fixes: $fixes, sessions: ($sessions | split(" ") | map(select(. != "")))}' &&
    rm -f "$DATA/inflight/$RUN"
}

# mark <x|!> <note>: set_state on the current item, found by id because the queue can change during a run.
mark() { local l; l=$(line_of "$cur_id" "$cur_block"); [ -n "$l" ] && set_state "$l" "$@"; }

discard_to() { git add -A >/dev/null 2>&1; git diff --cached --binary "$1" > "$2" 2>/dev/null; git reset -q --hard "$1"; git clean -fdq; }

open_pr() {
  git push -q -u origin "$BRANCH" || return 1
  local body
  body=$(jq -Rrn --arg run "$RUN" '
    [inputs | fromjson?] |
    map(select(.kind == "item" and .run == $run)) |
    "| Item | Outcome | Model | Review | Cost |\n|---|---|---|---|---|\n" +
    (map("| `\(.item)` \(.title) | \(.outcome) | \(.model)/\(.effort) | \(.review) | $\(.cost_usd) |") | join("\n"))' "$DATA/runs.jsonl")
  body="Factory run \`$RUN\`, stop reason \`$1\`.

$body

Review the artifacts first: \`$RUN_DIR/items/<item>/artifacts/\`, then the diff.

🤖 Generated with [Claude Code](https://claude.com/claude-code)"
  gh pr create -R "$GH_REPO" --base "$BASE_BRANCH" --head "$BRANCH" --title "factory: $RUN ($done_items items)" --body "$body"
}

finish() {
  local stop=$1 commits=0
  trap '' INT TERM HUP
  # Never leave a half-done item on the branch.
  [ "$in_item" = 1 ] && { discard_to "$item_start" "$ITEM_DIR/abandoned.patch"; record_item aborted; }
  if [ -n "$base_sha" ]; then
    commits=$(git rev-list --count "$base_sha..HEAD")
    if [ "$commits" -gt 0 ]; then
      echo "$BRANCH" >> "$DATA/pending/$REPO"
      [ "$PUSH" = 1 ] && { open_pr "$stop" || notify "$REPO $RUN: push or PR failed"; }
    fi
    rm -f "$DATA/active/$REPO"
    # Detached, so the factory worktree never holds a branch you want to check out yourself.
    # The verifier may have rewritten tracked files in place; those edits would block the detach.
    git reset -q --hard HEAD
    git checkout -q --detach "$start"
    # SETUP output (lockfiles, installs) is the factory's own; leaving it would pause the next run as DIRTY_TREE.
    git clean -fdxq -e .loop/
    [ "$commits" -gt 0 ] || git branch -q -D "$BRANCH"
  fi
  rm -f "$DATA/inflight/$RUN"
  log_row --arg ts "$(date -Is)" --arg run "$RUN" --arg repo "$REPO" --arg stop "$stop" --arg branch "${BRANCH:-}" \
    --argjson iters "$iters" --argjson items "$done_items" --argjson commits "$commits" \
    --argjson cost "$spent" --argjson dur "$((SECONDS - t_run))" \
    '{kind: "run", ts: $ts, run: $run, repo: $repo, stop: $stop, iterations: $iters, items_done: $items,
      commits: $commits, cost_usd: $cost, duration_s: $dur, branch: $branch}'
  echo "STOP_REASON=$stop run=$RUN iterations=$iters items_done=$done_items spent_usd=$spent open=$(open_count)"
  case $stop in
    SUCCESS|ITEM_CAP|NO_WORK) exit 0 ;;
    AGENT_ERROR|PERMISSION_DENIED|VERIFY_TIMEOUT|MAX_ITERS|DIRTY_TREE|GIT_ERROR|SETUP_ERROR)
      echo "$RUN $stop" > "$DATA/paused/$REPO"
      notify "$REPO paused: $stop in run $RUN. Fix, then: factory resume $REPO. Log: $RUN_DIR/run.log" ;;
    *) notify "$REPO run $RUN stopped: $stop. Log: $RUN_DIR/run.log" ;;
  esac
  exit 1
}

# Read the finished impl attempt's output (rc, budget) and add its cost to the run and item totals.
charge_attempt() {
  out=$(cat "$ITEM_DIR/agent.out")
  printf '%s\n' "$out" > "$ITEM_DIR/agent-$attempts.json"
  cost=$(jq -r '.total_cost_usd // empty' <<<"$out" 2>/dev/null) || cost=
  is_err=$(jq -r '.is_error // false' <<<"$out" 2>/dev/null) || is_err=true
  denials=$(jq -r '(.permission_denials // []) | length' <<<"$out" 2>/dev/null) || denials=0
  subtype=$(jq -r '.subtype // ""' <<<"$out" 2>/dev/null) || subtype=""
  sid=$(jq -r '.session_id // ""' <<<"$out" 2>/dev/null) || sid=""
  is_err=${is_err:-true} denials=${denials:-0}
  # Exited non-zero (timeout 124, SIGKILL 137) without reporting a cost: charge the attempt's whole budget so the caps cannot fail open.
  if [ -z "$cost" ]; then case $rc in 0|2|126|127) cost=0 ;; *) cost=$budget ;; esac; fi
  spent=$(add "$spent" "${cost:-0}"); item_impl=$(add "$item_impl" "${cost:-0}"); sessions="$sessions $sid"; ckpt
}

# Add the finished review's cost. Killed (timeout 124, SIGKILL 137) without a reported cost: its whole budget, as for impl.
charge_review() {
  local rcost; rcost=$(jq -r '.total_cost_usd // empty' "$ITEM_DIR/review.json" 2>/dev/null) || rcost=
  if [ -z "$rcost" ] && ! case $rrc in 0|2|126|127) true ;; *) false ;; esac; then
    read -r _ _ rcost <<<"$(role_route review)"
    rcost=$(awk -v b="$rcost" -v l="$LEFT_USD" 'BEGIN { printf "%s", (b < l) ? b : l }')
  fi
  spent=$(add "$spent" "${rcost:-0}"); item_verify=$(add "$item_verify" "${rcost:-0}"); ckpt
}
# judge.sh prints its total even when it is stopped half way.
charge_judges() { local c; c=$(cat "$ITEM_DIR/judge.out"); spent=$(add "$spent" "${c:-0}"); item_verify=$(add "$item_verify" "${c:-0}"); ckpt; }

# Ctrl-C or kill: drop the unfinished item and stop like any other named failure.
agent_pid=""
impl_pid="" review_pid="" verify_pid=""
# timeout (exec'd by agent.sh) forwards TERM to the CLI. The agent in flight is charged before finish records it.
stop_agent() {
  [ -n "$agent_pid" ] || return 0
  kill -TERM "$agent_pid" 2>/dev/null; wait "$agent_pid" 2>/dev/null; rc=$? rrc=$rc
  case $agent_pid in "$impl_pid") charge_attempt ;; "$review_pid") charge_review ;; "$verify_pid") ;; *) charge_judges ;; esac
}
trap 'stop_agent; finish INTERRUPTED' INT TERM HUP
# Background + wait, so a stop during setup is handled at once.
run_setup() {
  [ -n "${SETUP:-}" ] || return 0
  local src=0
  bash -c "$SETUP" > "$RUN_DIR/setup.log" 2>&1 &
  agent_pid=$! verify_pid=$!
  wait "$agent_pid" || src=$?
  agent_pid="" verify_pid=""
  [ "$src" -eq 0 ] && { setup_tree=$(git rev-parse 'HEAD^{tree}'); return 0; }
  # "soft": the attempt's own commit may have broken SETUP; the caller treats that as a failed attempt.
  [ "${1:-}" = soft ] && return 1
  finish SETUP_ERROR
}

cd "$REPO_DIR" || die "no repo at $REPO_DIR"
[ "$(open_count)" -gt 0 ] || finish NO_WORK
if git remote get-url origin >/dev/null 2>&1; then
  git fetch -q origin "$BASE_BRANCH" || finish GIT_ERROR
  start=origin/$BASE_BRANCH
else
  start=$BASE_BRANCH
fi
# Runs happen in the app's own worktree under $DATA, so your checkout (and its uncommitted work) is never touched.
if ! git -C "$WT" rev-parse --git-dir >/dev/null 2>&1; then
  git worktree prune; rm -rf "$WT"
  git worktree add -q --detach "$WT" "$start" || finish GIT_ERROR
fi
cd "$WT" || finish GIT_ERROR
[ -z "$(git status --porcelain)" ] || finish DIRTY_TREE
BRANCH=factory/$RUN
# Checkpoint before the branch and SETUP, so a hard kill during SETUP is recovered like any killed run.
mkdir -p "$DATA/inflight"; echo 0 > "$DATA/inflight/$RUN"
git checkout -q -b "$BRANCH" "$start" || finish GIT_ERROR
base_sha=$(git rev-parse HEAD)
run_setup
git reset -q --hard HEAD
set_cap() { cap=$(awk -v r="$MAX_USD_RUN" -v d="$DAILY_USD_CAP" -v s="$(spent_today "$RUN")" 'BEGIN { l = d - s; printf "%.2f", (r < l) ? r : l }'); }
set_cap
ge 0 "$cap" && finish BUDGET_USD
echo "=== run $RUN on $BRANCH from $start, budget \$$cap, $(open_count) open"

while :; do
  line=""; [ -n "$cur_id" ] && line=$(line_of "$cur_id" "$cur_block")
  [ -n "$line" ] || line=$(next_item)
  [ -n "$line" ] || finish SUCCESS
  if [ "$iters" -ge "$MAX_ITERS" ]; then
    # Between items nothing broke: stop cleanly. Only an item still being retried is a stuck run.
    [ -n "$cur_id" ] && finish MAX_ITERS
    finish ITEM_CAP
  fi
  block=$(item_block "$line")
  id=$(item_id <<<"$block")

  if [ "$id" != "$cur_id" ]; then
    # The item being retried left the queue (ticked or removed): drop its work and record it.
    [ -n "$cur_id" ] && { discard_to "$item_start" "$ITEM_DIR/abandoned.patch"; record_item aborted; }
    cur_id=$id cur_block=$block in_item=1 t_item=$SECONDS attempts=0 stalls=0 item_impl=0 item_verify=0 sessions="" verdict="" verify_ok="" verify_s=0
    item_start=$(git rev-parse HEAD)
    title=$(item_title <<<"$block"); type=$(field type <<<"$block"); type=${type:-feature}
    scope=$(field scope <<<"$block"); fixes=$(field fixes <<<"$block"); tag=$(field model <<<"$block")
    read -r model effort budget <<<"$(route "$type")"
    [ -n "$tag" ] && model=$tag
    ITEM_DIR=$RUN_DIR/items/$id
    # Two items can share an id (equal titles): keep each one's records in its own directory.
    n=1; while [ -e "$ITEM_DIR" ]; do n=$((n+1)); ITEM_DIR=$RUN_DIR/items/$id-$n; done
    mkdir -p "$ITEM_DIR"; printf '%s\n' "$block" > "$ITEM_DIR/item.md"
    rm -rf ".loop/artifacts/$id"
    if [ -z "$scope" ]; then
      mark '!' "blocked: no Scope: line, so the scope guard cannot run ($RUN)"
      record_item blocked; finish BLOCKED
    fi
  fi

  # An attempt never gets more than what is left under the run cap.
  set_cap
  LEFT_USD=$(awk -v c="$cap" -v s="$spent" 'BEGIN { printf "%.4f", c - s }'); export LEFT_USD
  ge 0 "$LEFT_USD" && finish BUDGET_USD
  budget=$(awk -v b="$budget" -v l="$LEFT_USD" 'BEGIN { printf "%s", (b < l) ? b : l }')
  iters=$((iters + 1)) attempts=$((attempts + 1))
  before=$(git rev-parse HEAD)
  prompt=$ITEM_DIR/prompt-$attempts.md
  { cat "$FACTORY/prompts/PROMPT.md"
    printf '\nVerifier: %s\nProof driver: %s %s [route ...]\n' "$VERIFY" "${PROOF:-none; write a short proof note with the Write tool to .loop/artifacts/}" "$id"
    printf '\nAllowed tools and shell commands (a trailing * matches any arguments):\n'; tr ';' '\n' <<<"$ALLOW_TOOLS" | sed 's/^/- /'
    printf '\n## Item %s\n\n%s\n' "$id" "$block"
    if [ -f "$ITEM_DIR/failure.txt" ]; then printf '\n## Previous attempt failed\n\n'; cat "$ITEM_DIR/failure.txt"; fi
  } > "$prompt"
  echo "=== [$iters] $id ($model/$effort, \$$budget) $title"
  rm -f .loop/BLOCKED
  rm -rf ".loop/artifacts/$id"
  allow_fable=0
  [[ $model == fable || $model == claude-fable-* ]] && allow_fable=1

  rc=0
  # Background + wait, so the INT/TERM trap runs at once instead of after the agent exits.
  ckpt "$budget"
  t_agent=$SECONDS
  ALLOW_FABLE=$allow_fable SYSTEM_FILE=$PWD/CLAUDE.md "$here/agent.sh" impl "$model" "$effort" "$budget" "$prompt" > "$ITEM_DIR/agent.out" &
  agent_pid=$! impl_pid=$!
  wait "$agent_pid" || rc=$?
  agent_pid="" impl_pid=""
  charge_attempt
  echo "    rc=$rc is_error=$is_err subtype=$subtype denials=$denials cost=$cost"

  # Hitting the item's dollar, turn or clock cap is a failed attempt (escalate), not a broken agent.
  capped=0
  # timeout exits 137 when it had to SIGKILL after the clock ran out; an earlier 137 is a real kill.
  at=${AGENT_TIMEOUT:-45m} at_n=${AGENT_TIMEOUT:-45m}; at_n=${at_n%[smhd]}
  case $at in *m) at_n=$((${at_n%.*} * 60));; *h) at_n=$((${at_n%.*} * 3600));; *d) at_n=$((${at_n%.*} * 86400));; *) at_n=${at_n%.*};; esac
  [[ $subtype == error_max* || $rc -eq 124 ]] && capped=1
  # agent.sh's timeout SIGKILLs only after --kill-after=30s; SECONDS is whole seconds, so a quick kill can read as 2s.
  { [ "$rc" -eq 137 ] && [ $((SECONDS - t_agent)) -ge $((at_n + 30)) ]; } && capped=1
  if [ "$capped" = 0 ]; then
    { [ "$rc" -eq 0 ] && [ "$is_err" = false ]; } || finish AGENT_ERROR
  fi
  [ "$denials" -eq 0 ] || finish PERMISSION_DENIED

  if [ -f .loop/BLOCKED ]; then
    reason=$(head -c 300 .loop/BLOCKED | tr '\r\n' '  ')
    mark '!' "blocked: $reason ($RUN)"
    discard_to "$item_start" "$ITEM_DIR/blocked.patch"
    record_item blocked; finish BLOCKED
  fi

  # Only committed work counts; anything left uncommitted is saved and dropped, so the guards judge what is kept.
  if [ -n "$(git status --porcelain)" ]; then discard_to HEAD "$ITEM_DIR/uncommitted-$attempts.patch"; fi
  # Guards: compare against the item's start, so tests added by an earlier attempt of this item stay editable.
  # guard_scan [fix]: sets $prot and $outside. With "fix" it judges the verifier's uncommitted edits to tracked files.
  guard_scan() {
  if [ "${1:-}" = fix ]; then changed=$fix_paths
  else changed=$( { git -c core.quotePath=false diff --no-renames --name-only "$item_start"; git -c core.quotePath=false ls-files --others --exclude-standard; } | sort -u); fi
  # Pathspec lists are newline-separated when any path has a space, else space-separated.
  # shellcheck disable=SC2206
  if [[ $PROTECT == *$'\n'* ]]; then mapfile -t p_all < <(printf '%s\n' "$PROTECT" | sed '/^$/d'); else p_all=($PROTECT); fi; p_all+=(.factory/)
  # shellcheck disable=SC2206
  if [[ $PROTECT_EXISTING == *$'\n'* ]]; then mapfile -t p_old < <(printf '%s\n' "$PROTECT_EXISTING" | sed '/^$/d'); else p_old=($PROTECT_EXISTING); fi
  # One pathspec at a time: git rejects the whole call for one bad path (e.g. ".."), which would unguard the rest.
  prot=$( { for p in "${p_all[@]}"; do git -c core.quotePath=false diff --name-only "$item_start" -- "$p" 2>/dev/null; done
            for p in "${p_old[@]}"; do git -c core.quotePath=false diff --name-only --diff-filter=MDR "$item_start" -- "$p" 2>/dev/null; done; } | sort -u)
  # VERIFY may run package.json scripts: those definitions are checks too, so only the rest of the file may change.
  # Subfolder npm apps count too: VERIFY may run (cd <dir> && npm run ...).
  while IFS= read -r pj; do
    [ -n "$pj" ] || continue
    s_old=$(git show "$item_start:$pj" 2>/dev/null | jq -S -c '.scripts // {}' 2>/dev/null)
    if [ "${1:-}" = fix ]; then s_new=$(jq -S -c '.scripts // {}' "$pj" 2>/dev/null); else s_new=$(git show "HEAD:$pj" 2>/dev/null | jq -S -c '.scripts // {}' 2>/dev/null); fi
    [ "$s_old" = "$s_new" ] || prot=$(printf '%s\n%s(scripts)' "$prot" "$pj" | sed '/^$/d' | sort -u)
  done < <(git -c core.quotePath=false ls-tree -r --name-only "$item_start" | grep -E '(^|/)package\.json$' | grep -Ev '(^|/)node_modules/')
  # Fix mode judges only the verifier's own edits, not SETUP's rewrites.
  if [ "${1:-}" = fix ] && [ -n "$prot" ]; then
    prot=$(while IFS= read -r f; do grep -Fxq -- "${f%(scripts)}" <<<"$changed" && printf '%s\n' "$f"; done <<<"$prot")
  fi
  outside=""
  [ -z "$prot" ] || return 0
  # Spaces inside a backtick code span are part of the path; shield them from word splitting.
  scope=$(awk -F'`' -v OFS='`' '{for(i=2;i<=NF;i+=2) gsub(/ /,"\001",$i)}1' <<<"$scope")
  # Route-group and dynamic-route folders such as app/(auth)/ and app/[slug]/ are part of the path: shield their brackets.
  scope=$(sed -E $'s#/\\(([^() /]*)\\)#/\x02\\1\x03#g; s#/\\[\\[([^][ /]*)\\]\\]#/\x06\\1\x07#g; s#/\\[([^][ /]*)\\]#/\x04\\1\x05#g' <<<"$scope")
  unshield() { s=${s//$'\002'/(}; s=${s//$'\003'/)}; s=${s//$'\006'/[[}; s=${s//$'\007'/]]}; s=${s//$'\004'/[}; s=${s//$'\005'/]}; }
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    ok=0
    [ "$f" = notes.md ] && ok=1
    scope=$(sed -E "s/(^|[[:space:](])[Dd][Oo]( +[Nn][Oo][Tt]|[Nn]'?[Tt]) /\1do not /g" <<<"$scope")
    for s in $(sed "s/[Dd]o not.*//; s/[][,;()\`'\"]/ /g" <<<"$scope"); do
      s=${s//$'\001'/ }; unshield; s=${s#"${s%%[! ]*}"}; s=${s%"${s##*[! ]}"}
      while [[ $s == ./?* ]]; do s=${s#./}; done
      [ "$f" = "$s" ] && ok=1
      [ -n "$s" ] && [[ $f == "$s"/* ]] && ok=1
      [[ $s == */* || $s == *.* ]] || continue
      s=${s%.}
      [ -n "$s" ] || continue
      [[ $f == "$s"* ]] && ok=1
    done
    # Paths after "Do not <verb>" are forbidden even inside an allowed prefix.
    forbidden=""
    case $scope in *[Dd]o\ not*) forbidden=$(sed -E "s/[Dd]o not +[A-Za-z]*/ /g; s/[][,;()\`'\"]/ /g" <<<"do not${scope#*[Dd]o not}") ;; esac
    for s in $forbidden; do
      s=${s//$'\001'/ }; unshield; s=${s#"${s%%[! ]*}"}; s=${s%"${s##*[! ]}"}
      s=${s%.}
      while [[ $s == ./?* ]]; do s=${s#./}; done
      [ -n "$s" ] || continue
      [ "$f" = "$s" ] && ok=0
      [[ $s == */* || $s == *.* ]] && [[ $f == "$s"* ]] && ok=0
    done
    [ "$ok" = 1 ] || outside="$outside $f"
  done <<<"$changed"
  }
  guard_scan
  if [ -n "$prot" ]; then
    mark '!' "failed: changed protected paths: $(echo $prot) ($RUN)"
    discard_to "$item_start" "$ITEM_DIR/guard.patch"
    record_item guard; finish GUARD_PROTECTED
  fi
  if [ -n "$outside" ]; then
    mark '!' "failed: changed paths outside Scope:$outside ($RUN)"
    discard_to "$item_start" "$ITEM_DIR/guard.patch"
    record_item guard; finish GUARD_SCOPE
  fi

  if [ "$(git rev-parse HEAD)" != "$before" ]; then committed=1 stalls=0; else committed=0 stalls=$((stalls + 1)); fi

  # Ignored files the attempt left behind must not help the verifier pass; rebuild what SETUP provides.
  git clean -fdxq -e .loop/
  setup_ok=1; run_setup soft || setup_ok=0
  # SETUP's own rewrites of tracked files are the factory's, not the verifier's: remember the tree they leave.
  setup_snap=$(git stash create 2>/dev/null) || setup_snap=""
  # A tree SETUP already passed on cannot have broken it: that failure is infrastructure.
  [ "$setup_ok" = 1 ] || [ "$(git rev-parse 'HEAD^{tree}')" != "$setup_tree" ] || finish SETUP_ERROR
  t_v=$SECONDS vrc=0
  if [ "$setup_ok" = 1 ]; then
    # Background + wait, so a stop during verification is handled at once (timeout leaves the terminal's process group).
    timeout --kill-after=30s "$VERIFY_TIMEOUT" bash -c "$VERIFY" > "$ITEM_DIR/verify-$attempts.log" 2>&1 &
    agent_pid=$! verify_pid=$!
    wait "$agent_pid" || vrc=$?
    agent_pid="" verify_pid=""
  else
    vrc=1
    { echo "SETUP failed on your committed tree, so the verifier did not run:"; tail -n 150 "$RUN_DIR/setup.log"; } > "$ITEM_DIR/verify-$attempts.log"
  fi
  verify_s=$((SECONDS - t_v))
  # 137 is a timeout only if the deadline passed; otherwise the verifier itself died from SIGKILL.
  vt=${VERIFY_TIMEOUT%[smhd]}
  case $VERIFY_TIMEOUT in *m) vt=$((${vt%.*} * 60));; *h) vt=$((${vt%.*} * 3600));; *d) vt=$((${vt%.*} * 86400));; *) vt=${vt%.*};; esac
  { { [ "$vrc" -eq 124 ] || [ "$vrc" -eq 137 ]; } && [ $((verify_s + 1)) -ge "$vt" ]; } && finish VERIFY_TIMEOUT
  # A verifier that fixes files in place and exits 0 passed only on its own edits: commit them so the branch passes too.
  fix_paths=""
  [ "$vrc" != 0 ] || fix_paths=$(git -c core.quotePath=false diff --no-renames --name-only "${setup_snap:-HEAD}")
  if [ -n "$fix_paths" ]; then
    guard_scan fix
    if [ -n "$prot$outside" ]; then
      echo "factory: the verifier edited files the guards forbid, so its fixes are not committed:$(echo $prot $outside)" | tee -a "$ITEM_DIR/verify-$attempts.log"
      vrc=1
    else
      mapfile -t fix_list <<<"$fix_paths"
      git add -- "${fix_list[@]}"
      git -c user.name=factory -c user.email=factory@localhost commit -qm "$id: apply the verifier's in-place fixes" || vrc=1
    fi
  fi
  # SETUP's leftover rewrites of tracked files must not reach the next agent's commits; untracked output stays.
  git reset -q --hard HEAD
  proof_ok=0
  [ -d ".loop/artifacts/$id" ] && [ -n "$(find ".loop/artifacts/$id" -type f -print -quit)" ] && proof_ok=1
  echo "    committed=$committed verify_rc=$vrc (${verify_s}s) proof=$proof_ok"

  if [ "$committed" = 1 ] && [ "$vrc" = 0 ] && [ "$proof_ok" = 1 ] && [ "$capped" = 0 ]; then
    verify_ok=1
    git diff "$item_start" HEAD > "$ITEM_DIR/diff.patch"
    cp "$ITEM_DIR/verify-$attempts.log" ".loop/artifacts/$id/verify.log"
    cp -r ".loop/artifacts/$id" "$ITEM_DIR/artifacts"
    set_cap
    LEFT_USD=$(awk -v c="$cap" -v s="$spent" 'BEGIN { l = c - s; printf "%.4f", (l > 0) ? l : 0 }'); export LEFT_USD
    ge 0 "$LEFT_USD" && finish BUDGET_USD
    read -r _ _ rbudget <<<"$(role_route review)"
    ckpt "$(awk -v b="$rbudget" -v l="$LEFT_USD" 'BEGIN { printf "%s", (b < l) ? b : l }')"
    "$here/review.sh" "$ITEM_DIR" "$id" "$item_start" > "$ITEM_DIR/review.json" 2>"$ITEM_DIR/review.err" &
    agent_pid=$! review_pid=$!
    rrc=0
    wait "$agent_pid" || rrc=$?
    agent_pid="" review_pid=""
    charge_review
    verdict=$(jq -r '.structured_output.verdict // "error"' "$ITEM_DIR/review.json" 2>/dev/null) || verdict=error
    [ -n "$verdict" ] || verdict=error
    # No verdict means nobody looked: keep the item open and its work in abandoned.patch, never tick it.
    [ "$verdict" != error ] || { echo "    review=error, see $ITEM_DIR/review.err"; ge "$spent" "$cap" && finish BUDGET_USD; finish AGENT_ERROR; }
    jq -c --arg from "review of $id" '.structured_output.findings[]? | . + {type: "finding", from: $from}' "$ITEM_DIR/review.json" 2>/dev/null |
      while read -r finding; do append_item "$finding" > /dev/null; done
    if [ "${JUDGES:-0}" = 1 ]; then
      set_cap
      LEFT_USD=$(awk -v c="$cap" -v s="$spent" 'BEGIN { l = c - s; printf "%.4f", (l > 0) ? l : 0 }'); export LEFT_USD
      ckpt "$LEFT_USD"
      "$here/judge.sh" "$ITEM_DIR" "$id" "$item_start" > "$ITEM_DIR/judge.out" &
      agent_pid=$!
      wait "$agent_pid"
      agent_pid=""
      charge_judges
    fi
    echo "    review=$verdict"
    mark x "done in $RUN, review $verdict"
    # Checkpoint for a hard kill (no trap runs): dispatch puts the branch back at this commit.
    mkdir -p "$DATA/active"; echo "$BRANCH $(git rev-parse HEAD)" > "$DATA/active/$REPO"
    record_item done
    done_items=$((done_items + 1)) cur_id=""
    [ "$done_items" -ge "$MAX_ITEMS" ] && finish ITEM_CAP
  else
    { [ "$committed" = 1 ] || echo "You made no commit."
      [ "$proof_ok" = 1 ] || echo "No proof in .loop/artifacts/$id/. Run the proof driver with item id $id."
      [ "$capped" = 0 ] || echo "The attempt hit its budget, turn or time cap ($subtype rc=$rc). Explore less; go straight to the change."
      if [ "$vrc" != 0 ]; then echo "The verifier failed (exit $vrc). Last 150 lines:"; tail -n 150 "$ITEM_DIR/verify-$attempts.log"; fi
    } > "$ITEM_DIR/failure.txt"
    nxt=$(next_rung "$model:$effort")
    if [ -z "$nxt" ] || [ "$stalls" -ge 2 ]; then
      mark '!' "failed after $attempts attempts in $RUN; see $ITEM_DIR/failure.txt"
      discard_to "$item_start" "$ITEM_DIR/failed.patch"
      record_item failed; finish NO_PROGRESS
    fi
    model=${nxt%%:*} effort=${nxt#*:} budget=$(jq -r .escalate_budget_usd "$ROUTING")
  fi
  set_cap
  ge "$spent" "$cap" && finish BUDGET_USD
done
