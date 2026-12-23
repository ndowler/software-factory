setup interrupt-verify
# The operator stops a run (Ctrl-C, or TERM from a service manager that sends KILL after a grace period) while the
# verifier runs. A real test suite takes minutes and VERIFY_TIMEOUT defaults to 15m. run.sh promises "Ctrl-C or kill:
# drop the unfinished item and stop like any other named failure", so the run must stop INTERRUPTED promptly, not
# after the verifier finishes on its own.
echo "VERIFY='touch \"$T/stub/vstarted\"; for i in \$(seq 150); do [ -f \"$T/stub/vrelease\" ] && break; sleep 0.2; done; scripts/verify.sh'" >> "$T/repos/t.env"
item "Fix bug" bug
plan ok review_pass
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -f "$T/stub/vstarted" ] && break; sleep 0.2; done
started=0; [ -f "$T/stub/vstarted" ] && started=1
kill -TERM "$pid"
for _ in $(seq 16); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
stopped=0; kill -0 "$pid" 2>/dev/null || stopped=1
# Let the verifier end so nothing is left running, then let the run finish.
touch "$T/stub/vrelease"
wait "$pid" 2>/dev/null
check "the verifier was running when the stop came"  [ "$started" = 1 ]
check "kill during the verifier stops the run within 8s" [ "$stopped" = 1 ]
check "the stop is named INTERRUPTED"                stop_is INTERRUPTED
