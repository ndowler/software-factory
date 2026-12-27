setup verify-ignored
# The repo ignores *.local (like .env files). Its verifier requires every file named in src/needs to exist.
(
  cd "$R" || exit 1
  printf '.loop/\n*.local\n' > .gitignore
  printf '#!/usr/bin/env bash\nfor f in $(cat src/needs 2>/dev/null); do [ -f "$f" ] || { echo "missing $f"; exit 1; }; done\n' > scripts/verify.sh
  git add -A && git commit -qm "ignore local files"
)
item "Read settings" feature "src/"
# The agent commits code that needs settings.local, but settings.local itself is git-ignored, so it never lands in
# the commit. Only committed work counts: the commit alone fails the verifier.
cat > "$T/stub/claude.sh" <<'EOF'
#!/usr/bin/env bash
prompt=$(cat)
case "$*" in *dontAsk*)
  printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[],"session_id":"r","structured_output":{"verdict":"pass","summary":"ok","findings":[]}}\n'; exit 0 ;;
esac
id=$(sed -n 's/^## Item \([A-Za-z0-9_-]*\).*/\1/p' <<<"$prompt" | head -n1)
echo settings.local > src/needs
echo "token=1" > settings.local
git add -A && git commit -qm "$id read settings" >/dev/null 2>&1
mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.2,"permission_denials":[],"session_id":"s1","result":"done"}\n'
EOF
chmod +x "$T/stub/claude.sh"
export CLAUDE_BIN=$T/stub/claude.sh
run
check "a commit that fails the verifier without an ignored leftover file is not ticked done" bash -c "! grep -q '^- \[x\]' '$Q'"
check "the run does not report SUCCESS for it"                                                bash -c "! grep -q 'STOP_REASON=SUCCESS ' '$LOG'"
