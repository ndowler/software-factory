export IMPROVE_DRY=1  # one clean round is enough here; improve-bar covers the default of two
improve_setup improve second
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: an open finding is tried again, and its row updated"  grep -q 'STOP_REASON=BAR_MET .* rounds=3 fixed=1 open=0 ' "$LOG"
