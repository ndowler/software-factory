# A verifier that fixes files in place (eslint --fix, prettier --write, biome check --write) exits 0 on its own
# edits. Those edits are thrown away, so the item must not be ticked done with a commit that still fails the check.
setup verify-fixes-in-place
(
  cd "$R" || exit 1
  printf '%s\n' '#!/usr/bin/env bash' '# Lint in write mode: every src/*.txt must start with "# fmt"; add it where missing.' \
    'for f in src/*.txt; do head -n1 "$f" | grep -qx "# fmt" || { printf "# fmt\n" | cat - "$f" > "$f.tmp" && mv "$f.tmp" "$f"; }; done' > scripts/fmt.sh
  printf '# fmt\nkeep\n' > src/keep.txt
  git add -A && git commit -qm "add formatter"
)
echo "VERIFY='bash scripts/fmt.sh && scripts/verify.sh'" >> "$T/repos/t.env"
item "Add a feature file" feature
plan ok review_pass
run

kept_passes_check() {
  grep -q '^- \[x\] Add a feature file' "$Q" || return 0
  local br f
  br=$(head -n1 "$T/data/pending/t" 2>/dev/null) || return 1
  [ -n "$br" ] || return 1
  for f in $(git -C "$R" diff --name-only main "$br" -- src/); do
    [ "$(git -C "$R" show "$br:$f" | head -n1)" = "# fmt" ] || { echo "kept $br:$f fails the check" >> "$LOG"; return 1; }
  done
}
check "the agent was called" test -s "$T/stub/calls.log"
check "an item ticked done keeps a commit that passes the verifier without the verifier's in-place fixes" kept_passes_check
