# Nothing is left under the daily cap when triage.sh starts (another app spent it a moment after dispatch checked).
# triage.sh must refuse before any agent call and must never log a negative cost, which would loosen the cap.
setup triage-no-budget-left
export DAILY_USD_CAP=1
jq -cn --arg ts "$(date -Is)" '{kind: "item", ts: $ts, run: "earlier-run", repo: "t", item: "x", outcome: "done", cost_usd: 1.00}' > "$T/data/runs.jsonl"
printf 'Add the thing to the page\n' > "$T/raw.md"
cat > "$T/stub/fail.sh" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
echo "$*" >> "$STUB_DIR/calls.log"
exit 1
EOF
chmod +x "$T/stub/fail.sh"
export CLAUDE_BIN=$T/stub/fail.sh
rc=0
"$T/runner/triage.sh" t inbox:x "$T/raw.md" >> "$LOG" 2>&1 || rc=$?
check "triage exits non-zero when the cap is spent" [ "$rc" != 0 ]
check "no agent call was made" [ ! -s "$STUB_DIR/calls.log" ]
check "no negative cost row was logged" bash -c "! jq -e -s 'any(.[]; (.cost_usd // 0) < 0)' '$T/data/runs.jsonl' > /dev/null"
