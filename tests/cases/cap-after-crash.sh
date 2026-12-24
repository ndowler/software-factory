setup cap-after-crash
# A run spends $2 on a failed first attempt, then the host dies (SIGKILL) during the escalated second attempt.
# The $2 was really spent, so the next run under a $3 daily cap must not hand an agent more than the $1 left.
cat > "$T/stub/crash.sh" <<EOF
#!/usr/bin/env bash
cat > /dev/null
b=\$(printf '%s ' "\$@" | sed -n 's/.*--max-budget-usd \([0-9.]*\).*/\1/p' | head -n1)
echo "\$b" >> "$T/stub/budgets"
n=\$(wc -l < "$T/stub/budgets")
if [ "\$n" = 2 ]; then kill -9 "\$(cat "$T/data/locks/t/pid")"; exit 137; fi
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":%s,"permission_denials":[],"result":"done"}\n' "\$b"
EOF
chmod +x "$T/stub/crash.sh"
export CLAUDE_BIN=$T/stub/crash.sh
echo "DAILY_USD_CAP=3" >> "$T/repos/t.env"
item "Fix bug" bug
timeout 50 "$T/runner/run.sh" t > "$LOG" 2>&1
sleep 2
check "first run got killed during its second agent call" [ "$(wc -l < "$T/stub/budgets")" -eq 2 ]
timeout 50 "$T/runner/run.sh" t > "$T/out2.log" 2>&1
cat "$T/out2.log" >> "$LOG"; echo "budgets given: $(tr '\n' ' ' < "$T/stub/budgets")" >> "$LOG"
over=$(sed -n '3,$p' "$T/stub/budgets" | awk '$1 > 1.0001' | head -n1)
check "after the crash no agent gets more than the \$1 left under the daily cap" [ -z "$over" ]
