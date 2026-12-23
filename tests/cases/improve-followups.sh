export IMPROVE_DRY=1  # one clean round is enough here; improve-bar covers the default of two
improve_setup improve followups
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: review follow-ups are done before the bar is met"     grep -q 'STOP_REASON=BAR_MET .* rounds=2 ' "$LOG"
check "improve: no follow-up is left in the queue"                    bash -c "[ \$(grep -c '^- \[x\] Close the gap' '$T'/data/improve/*/data/queue/self.md) = 3 ]"
