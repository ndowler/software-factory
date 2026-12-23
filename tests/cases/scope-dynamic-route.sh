setup scope-dynamic-route
# Dynamic-route folders keep their brackets: app/[slug]/ and optional catch-all app/[[...slug]]/.
# The agent changes only the two allowed pages; app/[[...auth]]/ is forbidden.
cat > "$T/stub/dyn.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/calls.log"
prompt=$(cat)
if ! grep -q '^## Diff' <<<"$prompt"; then
  id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
  mkdir -p "app/[slug]" "app/[[...slug]]"
  [ -f "$STUB_DIR/extra" ] || echo "export default 1" > "app/[slug]/page.tsx"; echo "export default 2" > "app/[[...slug]]/page.tsx"
  [ -f "$STUB_DIR/extra" ] && echo "export default 3" > app/other.tsx
  mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
  git add -A && git commit -qm "$id" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
else
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"session_id":"s2","structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
fi
EOF
chmod +x "$T/stub/dyn.sh"; export CLAUDE_BIN=$T/stub/dyn.sh
item "Add the slug pages" feature 'app/[slug]/page.tsx, app/[[...slug]]/page.tsx. Do not touch app/[[...auth]]/.'
run
check "changes inside dynamic-route Scope are not failed"  bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                                   grep -q '^- \[x\] Add the slug pages' "$Q"

setup scope-dynamic-route-leak
cp "$TMP/scope-dynamic-route/stub/dyn.sh" "$T/stub/dyn.sh"; export CLAUDE_BIN=$T/stub/dyn.sh
touch "$T/stub/extra"
item "Add the catch-all page" feature 'app/[[...slug]]/page.tsx'
run
check "app/ alone does not leak into Scope" stop_is GUARD_SCOPE
