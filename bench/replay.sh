#!/usr/bin/env bash
# Phase 7: replay past tasks across model/effort configs; record pass or fail and cost to bench.jsonl.
#   bench/replay.sh <label> [config ...]      configs default: sonnet:low sonnet:medium opus:medium opus:high
# A task is bench/tasks/<id>/ with task.env (REPO, BASE commit, SIZE small|medium|hard), item.md (the item text)
# and check.sh (the held-out check; it runs in the result checkout and the agent never sees it).
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../runner/lib.sh"
label=${1:?usage: replay.sh <label> [model:effort ...]}; shift
configs=("$@"); [ ${#configs[@]} -gt 0 ] || configs=(sonnet:low sonnet:medium opus:medium opus:high)
for t in "$here"/tasks/*/; do
  [ -f "$t/task.env" ] || continue
  task=$(basename "$t")
  ( set -a; . "$t/task.env"; set +a
    load_repo "$REPO"
    for cfg in "${configs[@]}"; do
      model=${cfg%%:*} effort=${cfg#*:}
      wt=$(mktemp -d)
      git -C "$REPO_DIR" worktree add -q --detach "$wt" "$BASE" || continue
      p=$(mktemp)
      { cat "$FACTORY/prompts/PROMPT.md"; printf '\nVerifier: %s\nProof driver: %s %s\n\n## Item %s\n\n' "$VERIFY" "${PROOF:-none}" "$task" "$task"; cat "$t/item.md"; } > "$p"
      [ -n "${SETUP:-}" ] && (cd "$wt" && bash -c "$SETUP") > /dev/null 2>&1
      out=$(cd "$wt" && SYSTEM_FILE=$wt/CLAUDE.md "$FACTORY/runner/agent.sh" impl "$model" "$effort" "${BENCH_BUDGET:-5}" "$p"); rc=$?
      pass=false
      (cd "$wt" && timeout "${VERIFY_TIMEOUT:-15m}" bash "$t/check.sh") > /dev/null 2>&1 && pass=true
      cost=$(jq -r '.total_cost_usd | numbers' <<<"$out" 2>/dev/null)
      if [ -z "$cost" ]; then
        case $rc in 0|2|126|127) cost=0 ;; *) cost=${BENCH_BUDGET:-5} ;; esac
      fi
      jq -cn --arg ts "$(date -Is)" --arg label "$label" --arg task "$task" --arg size "${SIZE:-medium}" --arg cfg "$cfg" \
        --argjson pass "$pass" --argjson cost "$cost" \
        '{ts: $ts, label: $label, task: $task, size: $size, config: $cfg, pass: $pass, cost_usd: $cost}' | tee -a "$DATA/bench.jsonl"
      git -C "$REPO_DIR" worktree remove --force "$wt"; rm -f "$p"
    done )
done
