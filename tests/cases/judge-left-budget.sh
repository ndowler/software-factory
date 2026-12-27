# Judges share the budget left under MAX_USD_RUN: four judges that each spend their whole --max-budget-usd must not overshoot it.
MAX_USD_RUN=0.9 setup judge-left-budget
item "Fix bug" bug
plan ok review_pass
cat > "$T/stub/wrap.sh" <<EOF
#!/usr/bin/env bash
cat > "\$STUB_DIR/prompt.txt"
if [ "\$(wc -l < "\$STUB_DIR/calls.log")" -ge 2 ]; then
  echo "\$*" >> "\$STUB_DIR/calls.log"
  b=0; prev=""
  for a in "\$@"; do [ "\$prev" = --max-budget-usd ] && b=\$a; prev=\$a; done
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":%s,"permission_denials":[],"structured_output":{"flag":false,"reason":"ok"}}\n' "\$b"
else
  "$SRC/tests/stub-claude.sh" "\$@" < "\$STUB_DIR/prompt.txt"
fi
EOF
chmod +x "$T/stub/wrap.sh"
export CLAUDE_BIN=$T/stub/wrap.sh
JUDGES=1 run
spent=$(sed -n 's/.*STOP_REASON=[A-Z_]* .*spent_usd=\([0-9.]*\).*/\1/p' "$LOG")
check "judges stay within MAX_USD_RUN=0.9 (spent $spent)" awk -v s="${spent:-99}" 'BEGIN { exit !(s <= 0.9001) }'
