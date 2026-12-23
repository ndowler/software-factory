# A triage call that fails after spending (here: it hits its budget cap, CLI exits 1 with total_cost_usd) still
# spent money. The daily cap sums logged spend, so that cost must count toward it.
setup triage-cost
export DAILY_USD_CAP=1
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n' > "$T/data/inbox/t.md"
plan capped
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
item "Next" bug
plan ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the \$2 failed triage counts toward the \$1 daily cap" grep -q 'daily cap reached' "$LOG"
