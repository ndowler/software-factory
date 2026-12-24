improve_setup improve hang
"$T/f/runner/improve.sh" > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 300); do [ -f "$T/stub/finder.pid" ] && break; sleep 0.2; done
sleep 1; kill -TERM "$pid"; wait "$pid" 2>/dev/null
check "improve: a stop during the hunt is named INTERRUPTED"  grep -q 'STOP_REASON=INTERRUPTED ' "$LOG"
check "improve: the finders do not live on"                   bash -c "! kill -0 $(cat "$T/stub/finder.pid") 2>/dev/null"
check "improve: the finders cut short are charged"            bash -c "! grep -q 'spent_usd=0 ' '$LOG'"
