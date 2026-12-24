# bin/factory note: "Noted for $a. Triage runs on the next dispatch". The person runs `factory dispatch` in a
# terminal (README quick start) and closes it while the first of two notes is being triaged (SIGHUP to the
# dispatch's process group; the CLI under `timeout` sits in its own group, as on a real terminal). Neither note
# may vanish: the next dispatch must still turn both into queue items.
setup note-hup
"$T/bin/factory" note -a t "Add the thing to the page" > "$LOG" 2>&1
"$T/bin/factory" note -a t "Add the other thing to the footer" >> "$LOG" 2>&1
# A branch awaiting review: dispatch does intake, then waits instead of starting a run.
(cd "$R" && git branch -q factory/hold)
mkdir -p "$T/data/pending"; echo factory/hold > "$T/data/pending/t"
plan triage_item triage_item triage_item triage_item
export REAL_STUB=$SRC/tests/stub-claude.sh
cat > "$T/stub/hup.sh" <<'EOF'
#!/usr/bin/env bash
if [ ! -f "$STUB_DIR/hup-sent" ]; then
  touch "$STUB_DIR/hup-sent"
  for _ in $(seq 50); do [ -s "$STUB_DIR/pgid" ] && break; sleep 0.2; done
  kill -HUP -- "-$(cat "$STUB_DIR/pgid")" 2>/dev/null
  sleep 1
  bash "$REAL_STUB" "$@"; rc=$?
  touch "$STUB_DIR/hup-done"; exit $rc
fi
exec bash "$REAL_STUB" "$@"
EOF
chmod +x "$T/stub/hup.sh"
set -m
CLAUDE_BIN=$T/stub/hup.sh "$T/runner/dispatch.sh" t >> "$LOG" 2>&1 &
pid=$!
echo "$pid" > "$T/stub/pgid"
wait "$pid" 2>/dev/null
set +m
for _ in $(seq 100); do [ -f "$T/stub/hup-done" ] && break; sleep 0.2; done
check "the dispatch was really cut off by the hangup" [ -f "$T/stub/hup-sent" ]
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "both notes reach the queue after a dispatch whose terminal closed during triage" \
  [ "$(grep -c '^- \[ \] Add the thing' "$Q")" = 2 ]
