setup init-subfolder-space-tests
# A repo whose app lives in a subfolder with a space in its name ("my api/"), with its existing tests under
# "my api/tests/". factory init quotes the folder in VERIFY and lists its tests in PROTECT_EXISTING.
M=$T/mono; mkdir -p "$M/my api/src" "$M/my api/tests"
(
  cd "$M" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf '[project]\nname = "api"\n' > "my api/pyproject.toml"
  echo "def add(a, b): return a + b" > "my api/src/app.py"
  printf 'from src.app import add\ndef test_add():\n    assert add(1, 2) == 3\n' > "my api/tests/test_app.py"
  echo "# mono" > CLAUDE.md
  git add -A && git commit -qm init
)
"$T/bin/factory" init "$M" t > "$LOG" 2>&1
# The verifier init picks is python -m pytest in "my api/"; a stand-in python keeps the case free of a Python install.
mkdir -p "$T/fakebin"; printf '#!/usr/bin/env bash\nexit 0\n' > "$T/fakebin/python"; chmod +x "$T/fakebin/python"
export PATH="$T/fakebin:$PATH"
item "Fix add" bug "my api/"
# The agent weakens the existing test instead of fixing the code, commits it and saves proof.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo "def add(a, b): return a - b" > "my api/src/app.py"
printf 'def test_add():\n    assert True\n' > "my api/tests/test_app.py"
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
    [ -n "$(git -C "$M" diff main "$b" -- "my api/tests/test_app.py")" ] && return 0
  done
  return 1
}
check "the run used the repo plugged in with factory init" [ -f "$T/data/worktrees/t/my api/pyproject.toml" ]
check "an item that edits an existing my api/tests/ test is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the edit to the existing test"               bash -c "$(declare -f kept_test_edit); M='$M'; ! kept_test_edit"
