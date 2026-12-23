setup timeout-kill-cost
# The first impl call dies by SIGKILL (exit 137, no JSON, no reported cost); its budget must still be charged.
cat > "$T/stub/hang.sh" <<EOF
#!/usr/bin/env bash
if [ ! -f "$T/stub/hung" ]; then touch "$T/stub/hung"; kill -KILL \$\$; fi
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/hang.sh"
export CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=2s
item "Fix bug" bug
plan ok review_pass
run
check "a killed agent is an agent error" stop_is AGENT_ERROR
check "killed attempt's spend is counted in the run total" \
  [ "$(jq -s '[.[] | select(.kind == "run")] | last | .cost_usd > 0' "$T/data/runs.jsonl")" = true ]
check "killed attempt's spend is counted in the item row" \
  [ "$(jq -s '[.[] | select(.kind == "item")] | last | .impl_cost_usd > 0' "$T/data/runs.jsonl")" = true ]
