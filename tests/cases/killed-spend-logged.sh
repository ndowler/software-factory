setup killed-spend-logged
# Run 1 is SIGKILLed during its second agent call; its checkpointed spend must land in runs.jsonl once, and its inflight file go.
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
run1=$(ls "$T/data/inflight")
timeout 50 "$T/runner/run.sh" t > "$T/out2.log" 2>&1
cat "$T/out2.log" >> "$LOG"
cost=$(jq -s --arg r "$run1" '[.[] | select(.kind == "item" and .run == $r and .outcome == "killed") | .cost_usd] | add // 0' "$T/data/runs.jsonl")
check "run 1 has a killed item row with spend" awk -v c="$cost" 'BEGIN { exit !(c > 0) }'
check "run 1 inflight file is gone" [ ! -e "$T/data/inflight/$run1" ]
"$T/reports/weekly.sh" > "$T/weekly.out" 2>&1
cat "$T/weekly.out" >> "$LOG"
total=$(sed -n 's/^| Total spend | \$\(.*\) |$/\1/p' "$T/weekly.out")
check "weekly Total spend includes it" awk -v t="${total:-0}" -v c="$cost" 'BEGIN { exit !(t + 0 == c + 0 && c > 0) }'
logged=$(jq -s '[.[] | select(.kind != "run") | .cost_usd] | add // 0' "$T/data/runs.jsonl")
. "$T/runner/lib.sh"
check "spent_today counts it once" awk -v s="$(spent_today)" -v l="$logged" 'BEGIN { exit !(s == l) }'
