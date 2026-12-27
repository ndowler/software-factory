setup proof-empty-folder
item "Add the badge" feature "src/"
# The agent commits a change and runs a proof driver that makes its screenshots folder, then crashes before
# saving anything: .loop/artifacts/<id>/ holds only an empty folder, so no proof was saved.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo badge > src/badge.txt
git add -A && git commit -qm "$id add badge" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id/screens"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
MAX_ITERS=1 run
check "an item whose proof folder holds no file is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "the run does not report SUCCESS for it"                     bash -c "! grep -q 'STOP_REASON=SUCCESS ' '$LOG'"
