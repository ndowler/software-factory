setup scope-dont-in-path
# "abandonTimer" contains "donT"; it is a path, not a Don't-touch clause.
item "Fix timer" bug "src/abandonTimer.ts, tests/timer.test.ts"
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
mkdir -p src tests
echo fix > src/abandonTimer.ts
echo fix > tests/timer.test.ts
git add -A && git commit -qm "$id fix" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
check "an item changing its own Scope paths is ticked done" grep -q '^- \[x\]' "$Q"
check "the run does not stop GUARD_SCOPE" bash -c "! grep -rq GUARD_SCOPE '$T' --include=*.log --include=STATE* 2>/dev/null"
