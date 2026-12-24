setup review-lockfile-diff
# README: "A second, read-only agent then reviews the diff". Adding one npm dependency regenerates package-lock.json;
# with a few hundred transitive packages its diff passes 200 KB. git sorts package-lock.json before package.json and
# src/, so the code change must still reach the reviewer, who has no git and cannot diff on its own.
cat > "$T/stub/lock.sh" <<EOF2
#!/usr/bin/env bash
case "\$*" in *acceptEdits*)
  { echo '{"packages": {'
    for i in \$(seq 1 3000); do printf '    "node_modules/pkg-%s": {"version": "1.0.%s", "resolved": "https://registry.npmjs.org/pkg-%s/-/pkg-%s-1.0.%s.tgz"},\n' \$i \$i \$i \$i \$i; done
    echo '}}'; } > package-lock.json
  echo 'export const rateLimit = (n) => n > 5 ? 429 : 200; // CODE_UNDER_REVIEW' > src/limit.js ;;
esac
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF2
chmod +x "$T/stub/lock.sh"; export CLAUDE_BIN=$T/stub/lock.sh
item "Add rate limiting with a new dependency" feature "src/, package-lock.json"
plan ok review_pass
run
check "the item reached review"                         grep -q 'review=pass' "$LOG"
check "the reviewer is shown the code change in src/"   grep -q 'CODE_UNDER_REVIEW' "$(item_dir)/review-prompt.md"
