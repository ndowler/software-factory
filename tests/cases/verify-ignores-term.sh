# run.sh names VERIFY_TIMEOUT as a stop reason and the config sets VERIFY_TIMEOUT=15m; README: "every run is logged
# with its cost and a named stop reason". A verifier that does not die on TERM (a test runner whose graceful
# shutdown hangs, a child that ignores TERM) must still be stopped once the clock runs out. The agent call already
# gets `timeout --kill-after=30s`; the verifier gets no KILL, so the run hangs forever, holds the app's lock, and
# every later dispatch reports the app busy with no stop reason and no notification.
setup verify-ignores-term
cat > "$T/stub/vhang.sh" <<EOF
trap '' TERM
echo \$\$ > "$T/stub/vpid"
exec sleep 120
EOF
echo "VERIFY='bash \"$T/stub/vhang.sh\"'" >> "$T/repos/t.env"
echo "VERIFY_TIMEOUT=2s" >> "$T/repos/t.env"
item "Fix bug" bug
plan ok review_pass
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 90); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
ended=0; kill -0 "$pid" 2>/dev/null || ended=1
named=0; stop_is VERIFY_TIMEOUT && named=1
# Clean up: the hung verifier only dies to KILL; then the run can end.
kill -9 "$(cat "$T/stub/vpid" 2>/dev/null)" 2>/dev/null
wait "$pid" 2>/dev/null
check "a verifier that ignores TERM is stopped and the run ends within 45s" [ "$ended" = 1 ]
check "the run stops with VERIFY_TIMEOUT"                                  [ "$named" = 1 ]
