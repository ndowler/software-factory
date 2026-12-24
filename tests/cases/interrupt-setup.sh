setup interrupt-setup
# A stop (TERM) while the per-attempt SETUP runs must end the run promptly as INTERRUPTED.
# SETUP is instant on the first call (run start); the second call (per-attempt, run.sh after the agent) starts a long child and waits for it.
echo "SETUP='if [ -f \"$T/stub/sfirst\" ]; then sleep 30 & echo \$! > \"$T/stub/setup.pid\"; touch \"$T/stub/sstarted\"; wait; else touch \"$T/stub/sfirst\"; fi'" >> "$T/repos/t.env"
item "Fix bug" bug
plan ok review_pass
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -f "$T/stub/sstarted" ] && break; sleep 0.2; done
started=0; [ -f "$T/stub/sstarted" ] && started=1
kill -TERM "$pid"
for _ in $(seq 16); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
stopped=0; kill -0 "$pid" 2>/dev/null || stopped=1
wait "$pid" 2>/dev/null
check "setup was running when the stop came"        [ "$started" = 1 ]
check "kill during setup stops the run within 8s"   [ "$stopped" = 1 ]
check "the stop is named INTERRUPTED"               stop_is INTERRUPTED
sleep 1
check "setup's child does not keep running after the stop" bash -c "! kill -0 $(cat "$T/stub/setup.pid") 2>/dev/null"
