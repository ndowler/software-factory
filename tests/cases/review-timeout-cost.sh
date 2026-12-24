setup review-timeout-cost
# The impl call is served normally; the review call hangs past AGENT_TIMEOUT and is killed with no reported cost.
cat > "$T/stub/hang.sh" <<EOF
#!/usr/bin/env bash
if [ -f "$T/stub/impl-done" ]; then exec sleep 30; fi
touch "$T/stub/impl-done"
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/hang.sh"
export CLAUDE_BIN=$T/stub/hang.sh AGENT_TIMEOUT=8s
item "Fix bug" bug
plan ok review_pass
run
check "killed review's spend is counted in the item row" \
  [ "$(jq -s '[.[] | select(.kind == "item")] | last | .verify_cost_usd > 0' "$T/data/runs.jsonl")" = true ]
check "killed review's spend is counted in the run total" \
  [ "$(jq -s '[.[] | select(.kind == "item")] | last | .impl_cost_usd' "$T/data/runs.jsonl")" != "$(jq -s '[.[] | select(.kind == "run")] | last | .cost_usd' "$T/data/runs.jsonl")" ]
