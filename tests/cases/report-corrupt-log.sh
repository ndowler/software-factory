setup report-corrupt-log
# runs.jsonl once got a half-written row (disk full, process killed mid-write). log_row starts the next row on a
# fresh line, and the daily cap skips the bad line; the Monday report (cron: factory report) must still render
# and count the good rows around it.
now=$(date -Is)
{ printf '{"kind":"item","ts":"%s","run":"r1","repo":"t","item":"a","model":"sonnet","effort":"medium","outcome":"done","attempts":1,"cost_usd":1,"verify_cost_usd":0.3,"verify_s":2,"fixes":""}\n' "$now"
  printf '{"kind":"triage","ts":"%s","repo":"t","so\n' "$now"
  printf '{"kind":"item","ts":"%s","run":"r2","repo":"t","item":"b","model":"sonnet","effort":"medium","outcome":"done","attempts":1,"cost_usd":2,"verify_cost_usd":0.3,"verify_s":2,"fixes":""}\n' "$now"
} > "$T/data/runs.jsonl"
"$T/bin/factory" report > "$LOG" 2>&1; rc=$?
check "factory report exits 0 despite one bad row"  [ "$rc" = 0 ]
check "report counts both done items"               grep -q '| Items done / failed / blocked / aborted | 2 / ' "$LOG"
