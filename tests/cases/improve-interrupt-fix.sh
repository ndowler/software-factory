improve_setup improve hangfix
"$T/f/runner/improve.sh" > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 600); do [ -f "$T/stub/fixer.pid" ] && break; sleep 0.2; done
sleep 1; kill -TERM "$pid"
for _ in $(seq 100); do kill -0 "$pid" 2>/dev/null || break; sleep 0.2; done
check "improve: a stop during a fix ends the loop promptly"  bash -c "! kill -0 $pid 2>/dev/null"
wait "$pid" 2>/dev/null
check "improve: the agent on the fix does not live on"       bash -c "! kill -0 $(cat "$T/stub/fixer.pid") 2>/dev/null"
check "improve: the agent on the fix is charged"             bash -c "grep -Eq 'STOP_REASON=INTERRUPTED .* spent_usd=[2-9]' '$LOG'"
check "improve: the failing test is not left on a branch"    bash -c "! git -C '$T/f' log --all --oneline | grep -q 'test: Remove the bug'"
check "improve: the report still names the finding as open"  bash -c "grep -q 'Remove the bug | open' '$T'/data/improve/*/report.md"
