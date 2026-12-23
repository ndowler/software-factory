setup hard-kill-orphan-branch
# An unattended run is killed hard (Windows Update reboot, OOM killer, power cut: SIGKILL, so no trap runs) after
# one item passed and was ticked, while the agent works on the second. The next dispatch must not strand the ticked
# item's commit on a branch nobody is told about: it has to be on the branch that waits for review (pending/<app>).
cat > "$T/stub/wrap.sh" <<EOF
#!/usr/bin/env bash
p=\$(cat)
if grep -q '^- \[ \] Second' <<<"\$p" && [ ! -f "$T/stub/killed" ]; then
  echo \$\$ > "$T/stub/agent.pid"
  for _ in \$(seq 150); do [ -f "$T/stub/release" ] && exit 1; sleep 0.2; done
  exit 1
fi
printf '%s\n' "\$p" | exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/wrap.sh"
export CLAUDE_BIN=$T/stub/wrap.sh
item "First" bug
item "Second" bug
plan ok review_pass ok review_pass
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -f "$T/stub/agent.pid" ] && break; sleep 0.2; done
kill -KILL "$pid" 2>/dev/null
touch "$T/stub/killed" "$T/stub/release"
wait "$pid" 2>/dev/null
sleep 2
old=$(git -C "$R" for-each-ref --format='%(refname:short)' 'refs/heads/factory/*' | head -n1)
c1=$(git -C "$R" rev-parse -q --verify "$old" 2>/dev/null)
check "first item passed and was ticked before the kill" grep -q '^- \[x\] First' "$Q"
"$T/runner/dispatch.sh" t > "$T/dispatch.log" 2>&1
LOG=$T/dispatch.log
pend=$(cat "$T/data/pending/t" 2>/dev/null)
check "the ticked item's commit is on the branch awaiting review" \
  bash -c "[ -n '$c1' ] && [ -n '$pend' ] && git -C '$R' merge-base --is-ancestor '$c1' '$pend'"
