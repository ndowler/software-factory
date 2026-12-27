# A write-mode formatter that also rewrites a committed file outside the item's Scope must not get that edit
# committed as "the verifier's in-place fixes": the guards judge those edits too.
setup verify-fix-guarded
(
  cd "$R" || exit 1
  mkdir -p lib
  printf 'util\n' > lib/util.txt
  printf '%s\n' '#!/usr/bin/env bash' \
    'for f in src/*.txt; do head -n1 "$f" | grep -qx "# fmt" || { printf "# fmt\n" | cat - "$f" > "$f.tmp" && mv "$f.tmp" "$f"; }; done' \
    'printf "# fmt\n" >> lib/util.txt' > scripts/fmt.sh
  git add -A && git commit -qm "add formatter"
)
echo "VERIFY='bash scripts/fmt.sh && scripts/verify.sh'" >> "$T/repos/t.env"
item "Add a feature file" feature "src/"
plan ok review_pass
run

no_util_edit() {
  local br
  br=$(head -n1 "$T/data/pending/t" 2>/dev/null) || return 0
  [ -n "$br" ] || return 0
  [ -z "$(git -C "$R" diff --name-only main "$br" -- lib/)" ]
}
check "the item is not ticked done" bash -c "! grep -q '^- \[x\] Add a feature file' '$Q'"
check "no pending branch holds the verifier's edit outside Scope" no_util_edit
