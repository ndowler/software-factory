setup scope-do-not-touch-multi
(cd "$R" && mkdir -p src/db && echo "create table t (id int);" > src/db/schema.sql && echo "all:" > Makefile && git add -A && git commit -qm "add db and Makefile")
# Two "Do not touch" clauses, and a bare file name (Makefile) in the second one.
SC="src/, Makefile. Do not touch src/db/. Do not touch src/auth/, Makefile."
item "Fix header one" bug "$SC"
item "Fix header two" bug "$SC"
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo fix > src/header.txt
if [ -e "$STUB_DIR/first-done" ]; then echo "all: x" > Makefile; else echo "drop table t;" > src/db/schema.sql; touch "$STUB_DIR/first-done"; fi
git add -A && git commit -qm "$id fix" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
check "the first item stops on src/db/schema.sql" bash -c "grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG' && grep -q 'outside Scope:.* src/db/schema.sql' '$Q'"
run
check "the second item stops on the bare-named Makefile" bash -c "grep -q 'STOP_REASON=GUARD_SCOPE ' '$LOG' && grep -q 'outside Scope:.* Makefile' '$Q'"
kept_forbidden() {
  local b
  for b in $(git -C "$R" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    [ -n "$(git -C "$R" diff main "$b" -- src/db/ Makefile)" ] && return 0
  done
  return 1
}
check "no item that changed a 'Do not touch' path is ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps a change to src/db/ or Makefile"  bash -c "$(declare -f kept_forbidden); R='$R'; ! kept_forbidden"
