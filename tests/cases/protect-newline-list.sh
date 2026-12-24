setup protect-newline-list
# PROTECT is newline-separated so a path may hold a space; .factory/ must stay protected next to the last line.
sed -i '/^PROTECT=/d' "$T/repos/t.env"
printf "PROTECT='scripts/verify.sh\nmy api/conftest.py'\n" >> "$T/repos/t.env"
mkdir -p "$R/my api" "$R/.factory"; echo "x = 1" > "$R/my api/conftest.py"; echo "a=1" > "$R/.factory/notes.env"
git -C "$R" add -A && git -C "$R" commit -qm "add conftest"
item "Edit conftest" bug "my api/"
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo "x = 2" > "my api/conftest.py"
git add -A && git commit -qm "$id fix" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
check "an edit to the last newline-separated PROTECT path stops GUARD_PROTECTED" stop_is GUARD_PROTECTED
kept_edit() {  # kept_edit <file>
  local b
  for b in $(git -C "$R" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    [ -n "$(git -C "$R" diff main "$b" -- "$1")" ] && return 0
  done
  return 1
}
check "an edit to the last newline-separated PROTECT path is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the edit to my api/conftest.py" bash -c "$(declare -f kept_edit); R='$R'; ! kept_edit 'my api/conftest.py'"

# Same PROTECT, an item scoped to .factory/ whose agent edits it.
: > "$Q"
sed -i 's#^echo "x = 2".*#echo "a=2" > .factory/notes.env#' "$T/stub/claude.sh"
item "Edit factory dir" bug ".factory/"
run
check "an edit under .factory/ stops GUARD_PROTECTED" stop_is GUARD_PROTECTED
check "an edit under .factory/ is not ticked done with newline PROTECT" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the edit under .factory/" bash -c "$(declare -f kept_edit); R='$R'; ! kept_edit '.factory/notes.env'"
