setup scope-space-folder
# prompts/ITEM_TEMPLATE.md: "Scope lists every path the item may change". factory init supports app folders
# whose name has a space ("my api/"), so an item for that app names its folder in Scope, as a Markdown code span.
cat > "$T/stub/sp.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/calls.log"
prompt=$(cat)
if ! grep -q '^## Diff' <<<"$prompt"; then
  id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
  mkdir -p "my api/src"; echo "def ping(): return 'pong'" > "my api/src/ping.py"
  mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
  git add -A && git commit -qm "$id" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
else
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"session_id":"s2","structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
fi
EOF
chmod +x "$T/stub/sp.sh"; export CLAUDE_BIN=$T/stub/sp.sh
item "Add a ping endpoint" feature '`my api/src/`'
run
check "a change under Scope: \`my api/src/\` passes the scope guard" bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                                            grep -q '^- \[x\] Add a ping endpoint' "$Q"
