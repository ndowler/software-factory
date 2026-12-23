setup cap-corrupt-log
# Today's spend already exceeds DAILY_USD_CAP, but runs.jsonl ends in a half-written row (disk filled up, or a
# process died mid-write). The daily cap must still hold: no new agent call, and the run stops BUDGET_USD.
today=$(date +%F)
{ printf '{"kind":"item","ts":"%sT01:00:00+00:00","repo":"t","item":"a","cost_usd":40}\n' "$today"
  printf '{"kind":"triage","ts":"%sT02:00:00+00:00","repo":"t","so' "$today"; } > "$T/data/runs.jsonl"
item "Fix bug" bug
plan ok review_pass
run
check "no agent call once the daily cap is spent" [ ! -s "$T/stub/calls.log" ]
check "run stops BUDGET_USD"                      stop_is BUDGET_USD
DAILY_USD_CAP=30 "$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch reports the daily cap"            grep -q 'daily cap reached' "$LOG"
