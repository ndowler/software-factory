#!/usr/bin/env bash
# Weekly report from runs.jsonl: rework rate, cost per item by model, cost per PR, verification share, stops.
#   reports/weekly.sh [days]      prints Markdown and saves it under $FACTORY_DATA/reports/
set -euo pipefail
. "$(dirname "$0")/../runner/lib.sh"
days=${1:-7}
since=$(date -d "$days days ago" +%F)
mkdir -p "$DATA/reports"
out=$DATA/reports/weekly-$(date +%F).md
[ -s "$DATA/runs.jsonl" ] || die "no runs yet in $DATA/runs.jsonl"
jq -Rrn --arg since "$since" --arg days "$days" '
  [inputs | fromjson?] |
  def r2: . * 100 | round / 100;
  def pct(a; b): if b > 0 then (a / b * 100 | round | tostring) + "%" else "n/a" end;
  . as $all
  | map(select(.ts >= $since)) as $w
  | ($w | map(select(.kind == "item"))) as $items
  | ($items | map(select(.outcome == "done"))) as $done
  | ($all | map(select(.kind == "item" and .fixes != "")) | map(.fixes)) as $fixed
  | ($w | map(select(.kind == "run"))) as $runs
  | ($runs | map(select(.commits > 0))) as $prs
  | ($items | map(.cost_usd) | add // 0) as $cost
  | ($items | map(.verify_cost_usd) | add // 0) as $vcost
  | "# Factory week ending \(now | strftime("%Y-%m-%d")) (last \($days) days)\n",
    "| Measure | Value |", "|---|---|",
    "| Items done / failed / blocked / aborted | \($done | length) / \($items | map(select(.outcome == "failed" or .outcome == "guard")) | length) / \($items | map(select(.outcome == "blocked")) | length) / \($items | map(select(.outcome == "aborted")) | length) |",
    "| Rework rate (done items a later item fixes) | \(pct($done | map(select(.item as $i | $fixed | index($i))) | length; $done | length)) |",
    "| Cost per done item | $\(if ($done | length) > 0 then ($done | map(.cost_usd) | add / length | r2) else 0 end) |",
    "| Cost per PR (runs with commits) | $\(if ($prs | length) > 0 then ($prs | map(.cost_usd) | add / length | r2) else 0 end) |",
    "| Spend on verification (review, judges) | \(pct($vcost; $cost)) |",
    "| Mean verifier duration | \(if ($items | length) > 0 then ($items | map(.verify_s) | add / length | round) else 0 end)s |",
    "| Triage spend | $\($w | map(select(.kind == "triage") | .cost_usd) | add // 0 | r2) |",
    "| Total spend | $\($w | map(select(.kind != "run") | .cost_usd) | add // 0 | r2) |",
    "",
    "## Cost per done item by model\n", "| Model/effort | Items | Mean cost | Mean attempts |", "|---|---|---|---|",
    ($done | group_by("\(.model)/\(.effort)")[] | "| \(.[0].model)/\(.[0].effort) | \(length) | $\(map(.cost_usd) | add / length | r2) | \(map(.attempts) | add / length | r2) |"),
    "",
    "## Stop reasons\n",
    ($runs | group_by(.stop)[] | "- \(.[0].stop): \(length)"),
    "",
    "Not collected yet: cycle time from label to merge, mutation score, lint violation count."
' "$DATA/runs.jsonl" | tee "$out"
