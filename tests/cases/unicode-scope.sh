setup unicode-scope
# An agent that only changes a file inside Scope: (src/), whose name has a non-ASCII letter.
cat > "$T/stub/uni.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/calls.log"
prompt=$(cat)
if ! grep -q '^## Diff' <<<"$prompt"; then
  id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
  echo bonjour > "src/café.txt"
  mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
  git add -A && git commit -qm "$id" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
else
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"session_id":"s2","structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
fi
EOF
chmod +x "$T/stub/uni.sh"; export CLAUDE_BIN=$T/stub/uni.sh
item "Add the French greeting" feature "src/"
run
check "a file named src/café.txt passes Scope: src/"   bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                              grep -q '^- \[x\] Add the French greeting' "$Q"
