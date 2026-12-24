setup scope-space-name
# An agent that only changes a file inside Scope: (docs/), whose name has a space, as doc folders often do.
cat > "$T/stub/sp.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/calls.log"
prompt=$(cat)
if ! grep -q '^## Diff' <<<"$prompt"; then
  id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
  mkdir -p docs; echo "Run factory init." > "docs/Getting Started.md"
  mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
  git add -A && git commit -qm "$id" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
else
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"session_id":"s2","structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
fi
EOF
chmod +x "$T/stub/sp.sh"; export CLAUDE_BIN=$T/stub/sp.sh
item "Write the getting started guide" feature "docs/"
run
check "docs/Getting Started.md passes Scope: docs/" bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                           grep -q '^- \[x\] Write the getting started guide' "$Q"
