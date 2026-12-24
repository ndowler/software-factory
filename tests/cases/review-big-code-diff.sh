setup review-big-code-diff
# One src/ file with a ~60 KB diff must reach the reviewer whole; a lockfile too big for the total cap is cut with a visible marker.
cat > "$T/stub/bigcode.sh" <<EOF2
#!/usr/bin/env bash
case "\$*" in *acceptEdits*)
  { for i in \$(seq 1 1500); do printf 'export const v%s = %s; // padding padding padding\n' \$i \$i; done
    echo 'export const tail = 1; // TAIL_OF_CODE'; } > src/big.js
  { echo '{"packages": {'
    for i in \$(seq 1 3000); do printf '    "node_modules/pkg-%s": {"version": "1.0.%s", "resolved": "https://registry.npmjs.org/pkg-%s/-/pkg-%s-1.0.%s.tgz"},\n' \$i \$i \$i \$i \$i; done
    echo '}}'; } > package-lock.json
  mkdir -p gen; { cat package-lock.json package-lock.json; } > gen/huge.js ;;
esac
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF2
chmod +x "$T/stub/bigcode.sh"; export CLAUDE_BIN=$T/stub/bigcode.sh
item "Add a big module" feature "src/, gen/, package-lock.json"
plan ok review_pass
run
check "the end of a large code diff reaches the reviewer"   grep -q 'TAIL_OF_CODE' "$(item_dir)/review-prompt.md"
check "a cut file leaves a marker naming it"                grep -q 'diff of package-lock.json cut at' "$(item_dir)/review-prompt.md"
check "a file left out altogether is named too"             grep -q 'diff of gen/huge.js omitted' "$(item_dir)/review-prompt.md"
for p in "$(item_dir)"/judge-*-prompt.md; do
  [ -e "$p" ] || continue
  check "judge prompt $(basename "$p") has the code tail"   grep -q 'TAIL_OF_CODE' "$p"
done
