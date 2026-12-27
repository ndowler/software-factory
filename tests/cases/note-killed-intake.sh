# `factory note`: "triage turns it into a queue item on the next dispatch"; dispatch.sh: "Triage failed: put the
# note back so the next dispatch tries again." Intake first moves the inbox into inbox/processed/ and only puts a
# note back from the dispatch process itself. When that process is killed outright during the triage call (power
# loss, Windows restart, Task Scheduler's "stop task"; no trap runs), the note sits untriaged in processed/ and
# no later dispatch ever looks at it: the request is silently gone from the inbox and never becomes an item.
setup note-killed-intake
cat > "$T/stub/die.sh" <<EOF
#!/usr/bin/env bash
# First call (the triage): kill the dispatch process that holds the app lock, as a power cut would.
if [ ! -f "$T/stub/died" ]; then touch "$T/stub/died"; cat > /dev/null
  kill -9 "\$(cat "$T/data/locks/t/pid")"; exit 1; fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/die.sh"
"$T/bin/factory" note -a t "Add a dark mode toggle to the header" > "$LOG" 2>&1
CLAUDE_BIN=$T/stub/die.sh "$T/runner/dispatch.sh" t >> "$LOG" 2>&1
sleep 1
check "the killed dispatch did triage nothing"  [ ! -s "$Q" ]
plan triage_item ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the next dispatch triages the note that was in flight when dispatch was killed"  grep -q 'Add the thing' "$Q"
