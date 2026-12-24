setup cap-after-crash-midnight
# Another app is mid-run. A checkpoint named for yesterday's run but touched today still counts against today's cap.
cat > "$T/stub/ok.sh" <<EOF
#!/usr/bin/env bash
cat > /dev/null
b=\$(printf '%s ' "\$@" | sed -n 's/.*--max-budget-usd \([0-9.]*\).*/\1/p' | head -n1)
echo "\$b" >> "$T/stub/budgets"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0,"permission_denials":[],"result":"done"}\n'
EOF
chmod +x "$T/stub/ok.sh"
export CLAUDE_BIN=$T/stub/ok.sh
echo "DAILY_USD_CAP=3" >> "$T/repos/t.env"
mkdir -p "$T/data/inflight"
y=$(date -d yesterday +%Y%m%d 2>/dev/null || date -v-1d +%Y%m%d)
echo 2 > "$T/data/inflight/$y-000000-other"
touch "$T/data/inflight/$y-000000-other"
item "Fix bug" bug
timeout 50 "$T/runner/run.sh" t > "$LOG" 2>&1
echo "budgets given: $(tr '\n' ' ' < "$T/stub/budgets" 2>/dev/null)" >> "$LOG"
over=$(awk '$1 > 1.0001' "$T/stub/budgets" 2>/dev/null | head -n1)
check "no agent gets more than the \$1 left" [ -z "$over" ]
check "the other app's checkpoint was left alone" [ -f "$T/data/inflight/$y-000000-other" ]
