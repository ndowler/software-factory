# SETUP that rewrites a tracked file outside Scope is the factory's own output: it must neither fail the guards
# nor be committed as "the verifier's in-place fixes". Only the formatter's edits are kept.
setup verify-fix-setup-tracked
(
  cd "$R" || exit 1
  mkdir -p lib
  printf 'lock\n' > lib/lock.txt
  printf '%s\n' '#!/usr/bin/env bash' \
    'for f in src/*.txt; do head -n1 "$f" | grep -qx "# fmt" || { printf "# fmt\n" | cat - "$f" > "$f.tmp" && mv "$f.tmp" "$f"; }; done' > scripts/fmt.sh
  git add -A && git commit -qm "add formatter and lock"
)
# The start-of-run SETUP is a no-op; only the per-attempt SETUP (after the agent) rewrites the tracked file.
echo "SETUP='if [ -f \"$T/stub/sfirst\" ]; then echo regen >> lib/lock.txt; else touch \"$T/stub/sfirst\"; fi'" >> "$T/repos/t.env"
echo "VERIFY='bash scripts/fmt.sh && scripts/verify.sh'" >> "$T/repos/t.env"
item "Add a feature file" feature "src/"
plan ok review_pass
run

branch_ok() {
  local br f
  br=$(head -n1 "$T/data/pending/t" 2>/dev/null) || return 1
  [ -n "$br" ] || return 1
  [ -z "$(git -C "$R" diff --name-only main "$br" -- lib/)" ] || return 1
  for f in $(git -C "$R" diff --name-only main "$br" -- src/); do
    [ "$(git -C "$R" show "$br:$f" | head -n1)" = "# fmt" ] || return 1
  done
}
check "the item is ticked done" grep -q '^- \[x\] Add a feature file' "$Q"
check "the branch keeps the formatter's fixes and none of SETUP's rewrites" branch_ok
