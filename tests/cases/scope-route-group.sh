setup scope-route-group
# Next.js and SvelteKit route groups put parentheses in real folder names: app/(marketing)/, app/(auth)/.
# The item may change the pricing page and must not touch the auth pages; the agent changes only the pricing page.
cat > "$T/stub/group.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/calls.log"
prompt=$(cat)
if ! grep -q '^## Diff' <<<"$prompt"; then
  id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
  mkdir -p "app/(marketing)/pricing"; echo "export default 1" > "app/(marketing)/pricing/page.tsx"
  mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
  git add -A && git commit -qm "$id" > /dev/null 2>&1
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.5,"permission_denials":[],"session_id":"s1"}\n'
else
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.3,"permission_denials":[],"session_id":"s2","structured_output":{"verdict":"pass","summary":"fine","findings":[]}}\n'
fi
EOF
chmod +x "$T/stub/group.sh"; export CLAUDE_BIN=$T/stub/group.sh
item "Add the pricing page" feature 'app/(marketing)/pricing/page.tsx. Do not touch app/(auth)/.'
run
check "a change inside Scope is not failed by the Do-not-touch path app/(auth)/"  bash -c "! grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG'"
check "the item is done"                                                         grep -q '^- \[x\] Add the pricing page' "$Q"
