export IMPROVE_DRY=1  # one clean round is enough here; improve-bar covers the default of two
# Two lenses need $1.50 each: the first round fits in $3.20, the second does not and must not count as clean.
improve_setup improve fails
IMPROVE_USD=3.2 "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a round it cannot afford is not run"   grep -q 'STOP_REASON=BUDGET_USD .* rounds=1 .* open=1 ' "$LOG"
echo fixes > "$T/stub/mode"; "$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: a defect left open is tried again"     grep -q 'STOP_REASON=BAR_MET .* fixed=1 open=0 ' "$LOG"
git -C "$T/f" merge -q "$(git -C "$T/f" branch --list 'improve/*' | tr -d ' ')"
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: what an earlier run settled stays so"  grep -q 'STOP_REASON=BAR_MET .* rounds=1 fixed=0 ' "$LOG"
