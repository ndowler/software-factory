# SETUP that rewrites a tracked file on its very first (start-of-run) call must not reach the first item's commit.
setup verify-fix-setup-tracked-first-item
(
  cd "$R" || exit 1
  mkdir -p lib
  printf 'lock\n' > lib/lock.txt
  printf '%s\n' '#!/usr/bin/env bash' \
    'for f in src/*.txt; do head -n1 "$f" | grep -qx "# fmt" || { printf "# fmt\n" | cat - "$f" > "$f.tmp" && mv "$f.tmp" "$f"; }; done' > scripts/fmt.sh
  git add -A && git commit -qm "add formatter and lock"
)
echo "SETUP='echo regen >> lib/lock.txt'" >> "$T/repos/t.env"
echo "VERIFY='bash scripts/fmt.sh && scripts/verify.sh'" >> "$T/repos/t.env"
item "Add a feature file" feature "src/"
plan ok review_pass
run

branch_ok() {
  local br
  br=$(head -n1 "$T/data/pending/t" 2>/dev/null) || return 1
  [ -n "$br" ] || return 1
  [ -z "$(git -C "$R" diff --name-only main "$br" -- lib/)" ] || return 1
}
check "the item is ticked done" grep -q '^- \[x\] Add a feature file' "$Q"
check "no GUARD_SCOPE stop" bash -c "! grep -rq STOP_REASON=GUARD_SCOPE '$T' --include=*.log --include=STATE* 2>/dev/null"
check "the branch has none of SETUP's rewrites" branch_ok
