setup protect-glob-delete
# PROTECT may hold a wildcard. Deleting a file it matches is a change to a protected path, also while another match is left.
(cd "$R" && echo a > eslint.config.js && echo b > vite.config.js && git add -A && git commit -qm "add configs")
sed -i "s#^PROTECT=.*#PROTECT='scripts/verify.sh *.config.js'#" "$T/repos/t.env"
cat > "$T/stub/del.sh" <<EOF
#!/usr/bin/env bash
case "\$*" in *acceptEdits*) git rm -q eslint.config.js ;; esac
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/del.sh"; export CLAUDE_BIN=$T/stub/del.sh
item "Fix bug" bug "src/, eslint.config.js"
plan ok review_pass
run
check "deleting a file that a PROTECT wildcard matches stops GUARD_PROTECTED" stop_is GUARD_PROTECTED
