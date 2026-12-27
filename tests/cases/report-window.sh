setup report-window
# The report says "(last 7 days)" and cron runs it every Monday at 08:00. A row from just after midnight seven
# days ago is more than 7 days old: it belonged to last Monday's report and must not be counted again in this one.
# (With RUN_HOURS=1-7, the config's own example, that is a whole night of runs and spend counted in two reports.)
old=$(date -Is -d "$(date -d '7 days ago' +%F) 00:00:00")
now=$(date -Is)
{ printf '{"kind":"item","ts":"%s","run":"r1","repo":"t","item":"a","model":"sonnet","effort":"medium","outcome":"done","attempts":1,"cost_usd":5,"verify_cost_usd":1,"verify_s":2,"fixes":""}\n' "$old"
  printf '{"kind":"item","ts":"%s","run":"r2","repo":"t","item":"b","model":"sonnet","effort":"medium","outcome":"done","attempts":1,"cost_usd":2,"verify_cost_usd":1,"verify_s":2,"fixes":""}\n' "$now"
} > "$T/data/runs.jsonl"
"$T/bin/factory" report 7 > "$LOG" 2>&1; rc=$?
check "factory report exits 0"                          [ "$rc" = 0 ]
check "report counts only the item from the last 7 days" grep -q '| Items done / failed / blocked / aborted | 1 / ' "$LOG"
check "total spend leaves out the older row"            grep -q '| Total spend | \$2 |' "$LOG"
