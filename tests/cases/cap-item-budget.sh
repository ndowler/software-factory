# An attempt may spend its whole --max-budget-usd. The run cap must still hold: an item routed at $2
# must not be handed more than the $1 left under MAX_USD_RUN.
MAX_USD_RUN=1 setup cap-item-budget
item "Fix bug" bug
# Stub: every call uses up exactly the budget it was given, then reports the budget cap.
cat > "$T/stub/spend.sh" <<'EOF'
#!/usr/bin/env bash
cat > /dev/null
b=0; prev=""
for a in "$@"; do [ "$prev" = --max-budget-usd ] && b=$a; prev=$a; done
printf '{"type":"result","subtype":"error_max_budget_usd","is_error":true,"total_cost_usd":%s,"permission_denials":[]}\n' "$b"
exit 1
EOF
chmod +x "$T/stub/spend.sh"
export CLAUDE_BIN=$T/stub/spend.sh
run
spent=$(sed -n 's/.*STOP_REASON=[A-Z_]* .*spent_usd=\([0-9.]*\).*/\1/p' "$LOG")
check "run stops on its dollar cap"            stop_is BUDGET_USD
check "run spend stays within MAX_USD_RUN=1 (spent $spent)" awk -v s="${spent:-99}" 'BEGIN { exit !(s <= 1.0001) }'
