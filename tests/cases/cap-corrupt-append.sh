setup cap-corrupt-append
# runs.jsonl ends in a half-written row with no newline; a full row logged after it must still count toward the cap.
today=$(date +%F)
printf '{"kind":"triage","ts":"%sT02:00:00+00:00","repo":"t","so' "$today" > "$T/data/runs.jsonl"
( DATA="$T/data"; . "$T/runner/lib.sh"
  log_row --arg ts "${today}T03:00:00+00:00" '{kind:"item",ts:$ts,repo:"t",item:"a",cost_usd:40}' )
item "Fix bug" bug
plan ok review_pass
run
check "no agent call once the daily cap is spent" [ ! -s "$T/stub/calls.log" ]
check "run stops BUDGET_USD"                      stop_is BUDGET_USD
DAILY_USD_CAP=30 "$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch reports the daily cap"            grep -q 'daily cap reached' "$LOG"
