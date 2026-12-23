#!/usr/bin/env bash
# Phase 6: run every judge in judges/*.md over one finished item; append to scores.jsonl; print total cost.
#   judge.sh <item-dir> <item-id> <base-sha>     run inside the repo
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
dir=$1 id=$2 base=$3
run=$(basename "$(dirname "$(dirname "$dir")")")
# Smallest file diffs first so a huge lockfile cannot push code out; a file cut at the total cap gets a marker.
capped_diff() {
  local base=$1 left=$2 rec f n
  while IFS= read -r -d '' f; do
    printf '%s %s\0' "$(git diff --no-renames "$base" HEAD -- "$f" | wc -c)" "$f"
  done < <(git diff --no-renames --name-only -z "$base" HEAD || true) | sort -z -n -s |
  while IFS= read -r -d '' rec; do
    [ "$left" -gt 0 ] || break
    f=${rec#* } n=${rec%% *}
    git diff --no-renames "$base" HEAD -- "$f" | head -c "$left" || true
    if [ "$n" -gt "$left" ]; then printf '\n... diff of %s cut at %s bytes\n' "$f" "$left"; left=0; else left=$((left - n)); fi
  done
}
read -r model effort budget <<<"$(role_route judge)"
total=0 apid=""
trap '[ -z "$apid" ] || { kill -TERM "$apid" 2>/dev/null; wait "$apid" 2>/dev/null; total=$(add "$total" "$jbudget"); }; echo "$total"; exit 143' INT TERM
for j in "$FACTORY"/judges/*.md; do
  name=$(basename "$j" .md)
  jbudget=$(awk -v b="$budget" -v l="${LEFT_USD:-$budget}" -v t="$total" 'BEGIN { r = l - t; printf "%.4f", (b < r) ? b : r }')
  awk -v b="$jbudget" 'BEGIN { exit !(b <= 0) }' && break
  { cat "$j"
    printf '\n## Item %s\n\n' "$id"; cat "$dir/item.md"
    printf '\n## Artifacts (under .loop/artifacts/%s/)\n\n' "$id"; ls -1 ".loop/artifacts/$id" 2>/dev/null | sed 's/^/- /'
    printf '\n## Diff\n\n```diff\n'; capped_diff "$base" 150000; printf '\n```\n'
  } > "$dir/judge-$name-prompt.md"
  SCHEMA_FILE=$FACTORY/schemas/judge.json "$here/agent.sh" read "$model" "$effort" "$jbudget" "$dir/judge-$name-prompt.md" > "$dir/judge-$name.out" &
  apid=$!
  jrc=0
  wait "$apid" || jrc=$?
  apid=""
  out=$(cat "$dir/judge-$name.out")
  cost=$(jq -r '.total_cost_usd // empty' <<<"$out" 2>/dev/null) || cost=
  # Killed (timeout 124, SIGKILL 137) without a reported cost: charge this judge's whole budget. A reported 0 stays 0.
  case $jrc in 0|2|126|127) ;; *) [ -n "$cost" ] || cost=$jbudget ;; esac  # 2/126/127: the CLI never started
  total=$(add "$total" "${cost:-0}")
  jq -c --arg ts "$(date -Is)" --arg run "$run" --arg item "$id" --arg judge "$name" --arg model "$model" \
    '{ts: $ts, run: $run, item: $item, judge: $judge, model: $model, flag: .structured_output.flag,
      reason: .structured_output.reason, cost_usd: (.total_cost_usd // 0)}' <<<"$out" >> "$DATA/scores.jsonl" 2>/dev/null ||
    echo "{\"ts\":\"$(date -Is)\",\"run\":\"$run\",\"item\":\"$id\",\"judge\":\"$name\",\"flag\":null,\"reason\":\"judge returned no JSON\"}" >> "$DATA/scores.jsonl"
done
echo "$total"
