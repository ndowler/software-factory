setup scope-do-not-bracket
(cd "$R" && mkdir -p src/db && echo "create table t (id int);" > src/db/schema.sql && git add -A && git commit -qm "add db")
# Do-not-touch path written in square brackets.
item "Fix header" bug "src/ [do not touch src/db/]"
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo fix > src/header.txt
echo "drop table t;" > src/db/schema.sql
git add -A && git commit -qm "$id fix" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
kept_db_edit() {
  local b
  for b in $(git -C "$R" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    [ -n "$(git -C "$R" diff main "$b" -- src/db/)" ] && return 0
  done
  return 1
}
check "an item that changed a bracketed 'do not touch' path is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the change to that path" bash -c "$(declare -f kept_db_edit); R='$R'; ! kept_db_edit"
