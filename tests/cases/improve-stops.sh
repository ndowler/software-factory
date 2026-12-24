improve_setup improve silent
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: silent finders are not a clean round"  grep -q 'STOP_REASON=AGENT_ERROR ' "$LOG"
check "improve: a silent agent is charged its budget"  [ "$(jq -s '.[0].cost_usd | round' "$T/data/runs.jsonl")" = 6 ]
CLAUDE_BIN=$T/no-such-cli "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a CLI that never started costs nothing" bash -c "grep -Eq 'STOP_REASON=AGENT_ERROR .* spent_usd=0(\.0*)? ' '$LOG'"
echo lazy > "$T/stub/mode"; "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a glance is not a clean round"         grep -q 'STOP_REASON=AGENT_ERROR ' "$LOG"
echo dirt >> "$T/f/README.md"
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: refuses a dirty factory checkout"      grep -q 'uncommitted changes' "$LOG"
