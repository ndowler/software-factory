# The claude login expires (or the network is down): every CLI call fails at once and reports what it spent,
# "total_cost_usd": 0, with exit 1. triage.sh charges the whole triage budget only when a killed call reported no
# cost ("Killed (timeout 124, SIGKILL 137) without a reported cost: charge the whole budget"). A pending note is
# retried on every dispatch, so charging $0.25 per failed try fills the daily cap with money never spent, and
# once the login is fixed the factory still refuses to work until midnight.
setup triage-zero-cost-error
export DAILY_USD_CAP=1
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n' > "$T/data/inbox/t.md"
cat > "$T/stub/loggedout.sh" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
echo '{"type":"result","subtype":"success","is_error":true,"result":"Invalid API key. Please run /login","total_cost_usd":0,"permission_denials":[]}'
exit 1
EOF
chmod +x "$T/stub/loggedout.sh"
for _ in 1 2 3 4 5; do CLAUDE_BIN=$T/stub/loggedout.sh "$T/runner/dispatch.sh" t >> "$LOG" 2>&1; done
check "the failed triage calls were retried" [ "$(rows 'select(.kind == "triage")')" -ge 4 ]
# Login fixed. A hand-queued item must run: nothing was spent today.
item "Next" bug
plan triage_human ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "dispatch does not report the daily cap after \$0 of failed calls" bash -c "! grep -q 'daily cap reached' '$LOG'"
check "the queued item runs once the login works" grep -q '^- \[x\] Next' "$Q"
