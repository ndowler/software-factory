improve_setup improve silent
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: silent finders are not a clean round"  grep -q 'STOP_REASON=AGENT_ERROR ' "$LOG"
check "improve: a silent agent is charged its share"   [ "$(jq -s '.[0].cost_usd | round' "$T/data/runs.jsonl")" = 25 ]
echo lazy > "$T/stub/mode"; "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a glance is not a clean round"         grep -q 'STOP_REASON=AGENT_ERROR ' "$LOG"
echo dirt >> "$T/f/README.md"
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: refuses a dirty factory checkout"      grep -q 'uncommitted changes' "$LOG"
