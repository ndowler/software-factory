improve_setup improve followups
"$T/f/runner/improve.sh" > "$LOG" 2>&1
check "improve: review follow-ups are done before the bar is met"     grep -q 'STOP_REASON=BAR_MET .* rounds=3 ' "$LOG"
check "improve: no follow-up is left in the queue"                    bash -c "[ \$(grep -c '^- \[x\] Close the gap' '$T'/data/improve/*/data/queue/self.md) = 3 ]"
