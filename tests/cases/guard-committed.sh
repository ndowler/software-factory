setup guard-committed
item "Fix bug" bug "src/"
# The agent weakens an existing test and commits it, then puts the file back with Edit and leaves that uncommitted.
# The commit still holds the test edit; the factory keeps only committed work, so the guards must judge the commit.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo fix > src/fix.txt
echo "# skipped" >> tests/a.test
git add -A && git commit -qm "$id fix" >/dev/null 2>&1
printf 'a\n' > tests/a.test
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
kept_test_edit() {
  local b
  for b in $(git -C "$R" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    [ -n "$(git -C "$R" diff main "$b" -- tests/a.test)" ] && return 0
  done
  return 1
}
check "a committed edit to an existing test stops GUARD_PROTECTED" stop_is GUARD_PROTECTED
check "the item with a committed test edit is not ticked done"    bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the committed test edit"           bash -c "$(declare -f kept_test_edit); R='$R'; ! kept_test_edit"
