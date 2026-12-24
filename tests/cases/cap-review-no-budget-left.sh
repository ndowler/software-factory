# DECISIONS.md: apps run in parallel and "The daily cap still sums spend across all apps." run.sh: "An attempt
# never gets more than what is left under the run cap." Here another app's item finishes ($1.50) while this run's
# impl attempt works ($1.50 of its $2), so the $3 daily cap is used up exactly when the impl ends. No further
# Claude call may start then: a call given a $0 budget still pays for its first request before the CLI can check
# the budget, so the review must not run and the day's spend must stay at $3.
setup cap-review-no-budget-left
export DAILY_USD_CAP=3
item "Fix bug in t" bug
cat > "$T/stub/spend.sh" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$T/stub/calls.log"
prompt=\$(cat)
review=0; for a in "\$@"; do [ "\$a" = dontAsk ] && review=1; done
if [ "\$review" = 1 ]; then
  # The first request of an Opus review of the diff is paid whatever --max-budget-usd says.
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
  exit 0
fi
# Meanwhile app b records a finished item that cost \$1.50.
printf '{"kind":"item","ts":"%s","run":"20000101-000000-b","repo":"b","item":"x","outcome":"done","cost_usd":1.5,"impl_cost_usd":1.5,"verify_cost_usd":0}\n' "\$(date -Is)" >> "$T/data/runs.jsonl"
id=\$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"\$prompt" | head -n1)
echo "\$id" > "src/\$id.txt"; mkdir -p ".loop/artifacts/\$id"; echo ok > ".loop/artifacts/\$id/proof.txt"
git add -A > /dev/null 2>&1; git commit -qm "\$id" > /dev/null 2>&1
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":1.5,"permission_denials":[],"session_id":"s","result":"done"}\n'
EOF
chmod +x "$T/stub/spend.sh"
export CLAUDE_BIN=$T/stub/spend.sh
run
total=$(jq -s '[.[] | select(.kind != "run") | .cost_usd] | add // 0' "$T/data/runs.jsonl")
check "the impl attempt ran" grep -q -- '--permission-mode acceptEdits' "$T/stub/calls.log"
check "the day's spend stays within the \$3 daily cap (spent \$$total today)" awk -v s="${total:-99}" 'BEGIN { exit !(s <= 3.0001) }'
