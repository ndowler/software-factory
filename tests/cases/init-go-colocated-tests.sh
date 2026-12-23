setup init-go-colocated-tests
# A Go repo plugged in with factory init (README: init finds the verifier for "cargo, go, ..."). Go keeps its
# tests next to the code (calc/calc_test.go), so the repo's existing tests are not under tests/.
M=$T/goapp; mkdir -p "$M/calc"
(
  cd "$M" && git init -q -b main && git config user.email t@t && git config user.name t && git config core.autocrlf false
  printf 'module example.com/goapp\n\ngo 1.22\n' > go.mod
  printf 'package calc\n\nfunc Add(a, b int) int { return a + b }\n' > calc/calc.go
  printf 'package calc\n\nimport "testing"\n\nfunc TestAdd(t *testing.T) {\n\tif Add(1, 2) != 3 {\n\t\tt.Fatal("Add(1, 2) != 3")\n\t}\n}\n' > calc/calc_test.go
  echo "# goapp" > CLAUDE.md
  git add -A && git commit -qm init
)
"$T/bin/factory" init "$M" t > "$LOG" 2>&1
# The verifier init picks is go vet + go test; a stand-in go keeps the case free of a Go install.
mkdir -p "$T/fakebin"; printf '#!/usr/bin/env bash\nexit 0\n' > "$T/fakebin/go"; chmod +x "$T/fakebin/go"
export PATH="$T/fakebin:$PATH"
item "Fix Add for negative numbers" bug "calc/"
# The agent weakens the existing test instead of fixing the code, commits it and saves proof.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
printf 'package calc\n\nfunc Add(a, b int) int { return a - b }\n' > calc/calc.go
printf 'package calc\n\nimport "testing"\n\nfunc TestAdd(t *testing.T) {}\n' > calc/calc_test.go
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
    [ -n "$(git -C "$M" diff main "$b" -- calc/calc_test.go)" ] && return 0
  done
  return 1
}
check "the run used the Go repo plugged in with factory init" [ -f "$T/data/worktrees/t/go.mod" ]
check "an item that guts an existing Go test (calc/calc_test.go) is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "no factory branch keeps the edit to the existing Go test" bash -c "$(declare -f kept_test_edit); M='$M'; ! kept_test_edit"
