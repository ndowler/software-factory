setup scope-span-list
# Paths listed together in one code span: the space after the comma must not stay on the second path.
cat > "$T/stub/sp.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
if ! grep -q '^## Diff' <<<"$prompt"; then
  id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
  echo x > tests/x.txt
  mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
  git add -A && git commit -qm "$id" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
else
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"session_id":"s2","structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
fi
EOF
chmod +x "$T/stub/sp.sh"; export CLAUDE_BIN=$T/stub/sp.sh
item "Add x" feature '`src/, tests/`'
run
check "a change under the second path of a span list passes the scope guard" bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done" grep -q '^- \[x\] Add x' "$Q"

setup scope-span-list-forbid
cat > "$T/stub/sp.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo x > Makefile
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
git add -A && git commit -qm "$id" > /dev/null 2>&1
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
EOF
chmod +x "$T/stub/sp.sh"; export CLAUDE_BIN=$T/stub/sp.sh
item "Add y" feature 'src/ Makefile. Do not touch `src/db/, Makefile`'
run
check "a path forbidden in a span list stops GUARD_SCOPE" stop_is GUARD_SCOPE
check "the item is not done" bash -c "! grep -q '^- \[x\] Add y' '$Q'"
