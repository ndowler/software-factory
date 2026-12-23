# DECISIONS.md: "The daily cap still sums spend across all apps", and triage spend counts toward it (triage-cost.sh).
# Today $0.95 of the $1 daily cap is already spent when dispatch finds a backlog of 12 inbox notes. Dispatch only
# checks the cap once, before intake, so every note is triaged at up to $0.25 each and the day ends far over the cap.
# Whatever dispatch spends must keep today's total within the cap, give or take the one call that crossed it.
setup cap-intake-triage
export DAILY_USD_CAP=1
mkdir -p "$T/data/inbox"
jq -cn --arg ts "$(date -Is)" '{kind: "item", ts: $ts, run: "earlier-run", repo: "t", item: "x", outcome: "done", cost_usd: 0.95}' > "$T/data/runs.jsonl"
for i in $(seq 12); do printf 'Add widget number %s to the page\n\n' "$i" >> "$T/data/inbox/t.md"; done
# Stub: every call spends $0.25 or its whole budget when that is smaller, and triages into a clear item.
cat > "$T/stub/spend.sh" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
echo "$*" >> "$STUB_DIR/calls.log"
b=0; prev=""
for a in "$@"; do [ "$prev" = --max-budget-usd ] && b=$a; prev=$a; done
c=$(awk -v b="$b" 'BEGIN { printf "%.4f", (b < 0.25) ? b : 0.25 }')
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":%s,"permission_denials":[],"session_id":"s","result":"done","structured_output":{"decision":"item","reason":"clear","title":"Add a widget","type":"feature","scope":"src/","done_when":"scripts/verify.sh exits 0","proof":"verifier output"}}\n' "$c"
EOF
chmod +x "$T/stub/spend.sh"
export CLAUDE_BIN=$T/stub/spend.sh
timeout 50 "$T/runner/dispatch.sh" t > "$LOG" 2>&1
total=$(jq -Rn '[inputs | fromjson? | select(.kind != "run") | .cost_usd // 0] | add // 0' "$T/data/runs.jsonl")
echo "spent today: \$$total" >> "$LOG"
check "dispatch keeps today's spend within the \$1 daily cap plus one \$0.25 call (spent \$$total)" \
  awk -v s="${total:-99}" 'BEGIN { exit !(s <= 1.2501) }'
