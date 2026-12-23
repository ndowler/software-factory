improve_setup improve silent
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: silent finders are not a clean round"  grep -q 'STOP_REASON=AGENT_ERROR ' "$LOG"
check "improve: a silent agent is charged its share"   [ "$(jq -s '.[0].cost_usd | round' "$T/data/runs.jsonl")" = 25 ]
echo fixes > "$T/stub/mode"
IMPROVE_USD=0.2 "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: the dollar cap stops the loop"         grep -q 'STOP_REASON=BUDGET_USD .* open=1 ' "$LOG"
echo dirt >> "$T/f/README.md"
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: refuses a dirty factory checkout"      grep -q 'uncommitted changes' "$LOG"
git -C "$T/f" checkout -q -- README.md
echo fixes > "$T/stub/mode"; "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a defect left open is tried again"     grep -q 'STOP_REASON=BAR_MET .* fixed=1 open=0 ' "$LOG"
git -C "$T/f" merge -q "$(git -C "$T/f" branch --list 'improve/*' | tr -d ' ')"
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: what an earlier run settled stays so"  grep -q 'STOP_REASON=BAR_MET .* rounds=2 fixed=0 ' "$LOG"
