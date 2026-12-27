# Cron's PATH lacks the claude CLI (it installs to ~/.local/bin), so every call exits 127 "command not found"
# before anything reaches Anthropic. triage.sh charges the whole budget only for a call that was killed:
# "Killed (timeout 124, SIGKILL 137) without a reported cost: charge the whole budget". A pending note is retried
# on every dispatch, so charging $0.25 per try fills the daily cap with money never spent, and once the operator
# fixes PATH the factory still refuses to work until midnight.
setup cli-missing-cost
export DAILY_USD_CAP=1
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n' > "$T/data/inbox/t.md"
for _ in 1 2 3 4 5; do CLAUDE_BIN=$T/stub/not-installed/claude "$T/runner/dispatch.sh" t >> "$LOG" 2>&1; done
check "the failed triage calls were retried" [ "$(rows 'select(.kind == "triage")')" -ge 4 ]
# PATH fixed. A hand-queued item must run: nothing was spent today.
item "Next" bug
plan triage_human ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "dispatch does not report the daily cap after calls that never started" bash -c "! grep -q 'daily cap reached' '$LOG'"
check "the queued item runs once the CLI is found" grep -q '^- \[x\] Next' "$Q"
