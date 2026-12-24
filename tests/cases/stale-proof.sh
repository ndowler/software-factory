setup stale-proof
item "Fix bug" bug
# Attempt 1 commits broken work and saves proof of it; the verifier fails. Attempt 2 commits the fix but saves no
# proof. "Missing proof fails an attempt" (DECISIONS.md): attempt 2 must not pass on the failed attempt's proof.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
if grep -q '^## Previous attempt failed' <<<"$prompt"; then
  rm -f src/BROKEN
else
  touch src/BROKEN
  mkdir -p ".loop/artifacts/$id"; echo "screenshot of the broken page" > ".loop/artifacts/$id/proof.txt"
fi
git add -A && git commit -qm "$id attempt" >/dev/null 2>&1
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
check "an attempt that saved no proof is not ticked done on an earlier attempt's proof" bash -c "! grep -q '^- \[x\]' '$Q'"
