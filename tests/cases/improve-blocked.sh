export IMPROVE_DRY=1
improve_setup improve blocked
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a review follow-up that could not be done keeps the bar unmet"  grep -q 'STOP_REASON=OPEN_FINDINGS ' "$LOG"
check "improve: the report names it"  bash -c "grep -q '^- \[!\] Close the gap' '$T'/data/improve/*/report.md"
