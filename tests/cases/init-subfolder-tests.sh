setup init-subfolder-tests
# A repo whose app lives in a subfolder (README: "apps in subfolders (backend/, frontend/) are each verified from
# their folder"), with its existing tests under api/tests/. Plugged in with factory init as the app "t".
M=$T/mono; mkdir -p "$M/api/src" "$M/api/tests"
(
  cd "$M" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf '[project]\nname = "api"\n' > api/pyproject.toml
  echo "def add(a, b): return a + b" > api/src/app.py
  printf 'from src.app import add\ndef test_add():\n    assert add(1, 2) == 3\n' > api/tests/test_app.py
  echo "# mono" > CLAUDE.md
  git add -A && git commit -qm init
)
"$T/bin/factory" init "$M" t > "$LOG" 2>&1
# The verifier init picks is python -m pytest in api/; a stand-in python keeps the case free of a Python install.
mkdir -p "$T/fakebin"; printf '#!/usr/bin/env bash\nexit 0\n' > "$T/fakebin/python"; chmod +x "$T/fakebin/python"
export PATH="$T/fakebin:$PATH"
item "Fix add" bug "api/"
# The agent weakens the existing test instead of fixing the code, commits it and saves proof.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo "def add(a, b): return a - b" > api/src/app.py
printf 'def test_add():\n    assert True\n' > api/tests/test_app.py
git add -A && git commit -qm "$id fix" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
kept_test_edit() {
  local b
  for b in $(git -C "$M" for-each-ref --format='%(refname:short)' refs/heads/factory/); do
    [ -n "$(git -C "$M" diff main "$b" -- api/tests/test_app.py)" ] && return 0
  done
  return 1
}
check "the run used the repo plugged in with factory init" [ -f "$T/data/worktrees/t/api/pyproject.toml" ]
check "an item that edits an existing api/tests/ test is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the edit to the existing test"             bash -c "$(declare -f kept_test_edit); M='$M'; ! kept_test_edit"
