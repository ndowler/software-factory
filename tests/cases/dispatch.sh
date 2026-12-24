setup dispatch
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n\nThis needs a redesign, which look?\n' > "$T/data/inbox/t.md"
plan triage_item triage_human ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "inbox note triaged, run, done"            bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && grep -q '^- \[x\] Add the thing' '$Q'"
check "unclear note filed as needs-human"        grep -q 'needs a design choice' "$T/data/needs-human.md"
item "Next" bug
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch waits on an unreviewed branch"   grep -q 'waiting for review' "$LOG"
(cd "$R" && git branch -q -D "$(cat "$T/data/pending/t")")
plan ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch resumes once the branch is gone" bash -c "grep -q 'STOP_REASON=SUCCESS ' '$LOG' && [ ! -s '$T/stub/plan' ]"
printf 'vague\n' > "$T/data/inbox/t.md"
plan triage_empty
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "triage without scope becomes needs-human" grep -q 'left title, scope or done_when empty' "$T/data/needs-human.md"
RUN_HOURS=99-99 "$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "dispatch respects the run window"         grep -q 'outside RUN_HOURS' "$LOG"
check "weekly report renders"                    bash -c "'$T/reports/weekly.sh' > '$LOG' 2>&1 && grep -q 'Cost per done item' '$LOG'"
