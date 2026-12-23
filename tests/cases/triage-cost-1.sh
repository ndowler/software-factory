# README: "every run is logged with its cost"; DAILY_USD_CAP and the weekly report's "Triage spend" read
# runs.jsonl. A triage call that hits its budget cap still bills, so its cost must be recorded.
setup triage-cost
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n' > "$T/data/inbox/t.md"
plan capped
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
"$T/reports/weekly.sh" >> "$LOG" 2>&1
check "a failed triage's \$2 shows in the report's triage spend" grep -q '| Triage spend | \$2 |' "$LOG"
