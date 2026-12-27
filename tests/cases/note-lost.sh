# bin/factory note: "Noted for $a. Triage runs on the next dispatch". When that triage call fails (an API error,
# a timeout), the note must still reach the queue on a later dispatch rather than vanish.
setup note-lost
"$T/bin/factory" note -a t "Add the thing to the page" > "$LOG" 2>&1
plan error
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
plan triage_item ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "a note whose triage failed is triaged on the next dispatch" grep -q '^- \[.\] Add the thing' "$Q"
