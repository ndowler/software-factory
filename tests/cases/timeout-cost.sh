setup timeout-cost
# The first impl call hangs past AGENT_TIMEOUT and is killed: exit 124, no JSON, so no reported cost.
# The real session spent money up to its --max-budget-usd before the kill; counting it as $0 lets the caps fail open.
cat > "$T/stub/hang.sh" <<EOF
#!/usr/bin/env bash
if [ ! -f "$T/stub/hung" ]; then touch "$T/stub/hung"; exec sleep 30; fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/hang.sh"
export CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=8s
item "Fix bug" bug
plan ok review_pass
run
check "run finishes after the escalated attempt" stop_is SUCCESS
# The stub reports $0.5 for the second attempt and $0.3 for review; the killed attempt must add more than nothing.
check "killed attempt's spend is counted in the item row" \
  [ "$(jq -s '[.[] | select(.kind == "item")] | last | .impl_cost_usd > 0.5' "$T/data/runs.jsonl")" = true ]
check "killed attempt's spend is counted in the run total" \
  [ "$(jq -s '[.[] | select(.kind == "run")] | last | .cost_usd > 0.8' "$T/data/runs.jsonl")" = true ]
