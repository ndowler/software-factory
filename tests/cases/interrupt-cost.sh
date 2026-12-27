setup interrupt-cost
# The run is killed while the agent works; the agent reports $1.50 on TERM. That spend must be in the item row and the run row.
cat > "$T/stub/slow.sh" <<EOF
#!/usr/bin/env bash
cat > /dev/null
trap 'printf "{\"type\":\"result\",\"subtype\":\"success\",\"is_error\":false,\"total_cost_usd\":1.5,\"permission_denials\":[]}\n"; exit 0' TERM
echo \$\$ > "$T/stub/agent.pid"
sleep 25 &
wait \$!
EOF
chmod +x "$T/stub/slow.sh"
export CLAUDE_BIN=$T/stub/slow.sh
item "Fix bug" bug
"$T/runner/run.sh" t > "$LOG" 2>&1 &
pid=$!
for _ in $(seq 50); do [ -f "$T/stub/agent.pid" ] && break; sleep 0.2; done
kill -TERM "$pid"
for _ in $(seq 16); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
check "the stop is named INTERRUPTED"                    stop_is INTERRUPTED
check "interrupted attempt's spend is in the run total"  \
  [ "$(jq -s '[.[] | select(.kind == "run")] | last | .cost_usd == 1.5' "$T/data/runs.jsonl")" = true ]
check "interrupted attempt's spend is in the item row"   \
  [ "$(jq -s '[.[] | select(.kind == "item")] | last | .impl_cost_usd == 1.5' "$T/data/runs.jsonl")" = true ]
pkill -f "$T/stub/slow.sh" 2>/dev/null
wait "$pid" 2>/dev/null
true
