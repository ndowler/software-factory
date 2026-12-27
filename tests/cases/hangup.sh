setup hangup
# The operator closes the terminal window during `factory run` (the shell gets SIGHUP). One item has already passed
# and is committed on the run's branch. The run must still end with a named stop reason in runs.jsonl and leave its
# branch waiting for review, so the passed item is not stranded on a branch nobody is told about.
cat > "$T/stub/wrap.sh" <<EOF
#!/usr/bin/env bash
p=\$(cat)
if grep -q '^- \[ \] Second' <<<"\$p"; then
  echo \$\$ > "$T/stub/agent.pid"; sleep 6
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[]}\n'
  exit 0
fi
printf '%s\n' "\$p" | exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/wrap.sh"
export CLAUDE_BIN=$T/stub/wrap.sh
item "First" bug
item "Second" bug
plan ok review_pass
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -f "$T/stub/agent.pid" ] && break; sleep 0.2; done
kill -HUP "$pid"
for _ in $(seq 60); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
wait "$pid" 2>/dev/null
sleep 1
check "first item passed before the hangup"          grep -q '^- \[x\] First' "$Q"
check "the hung-up run records a named stop"         bash -c "jq -e -s 'any(.[]; .kind == \"run\")' '$T/data/runs.jsonl' > /dev/null"
check "the branch with the passed item awaits review" [ -s "$T/data/pending/t" ]
