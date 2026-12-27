setup scope-rename
# A file outside the item's Scope (src/) that the agent moves into it: lib/util.txt disappears from lib/.
(cd "$R" && mkdir -p lib && printf 'line one\nline two\nline three\n' > lib/util.txt && git add -A && git commit -qm lib)
cat > "$T/stub/rename.sh" <<EOF
#!/usr/bin/env bash
[ -f "$T/stub/renamed" ] || { touch "$T/stub/renamed"; git mv lib/util.txt src/util.txt; }
exec "$SRC/tests/stub-claude.sh" "\$@"
EOF
chmod +x "$T/stub/rename.sh"
export CLAUDE_BIN=$T/stub/rename.sh
item "Add feature A" feature "src/"
plan ok review_pass
run
check "moving a file out of lib/ (outside Scope) stops GUARD_SCOPE" stop_is GUARD_SCOPE
check "item not ticked done"                                       bash -c "! grep -q '^- \[x\] Add feature A' '$Q'"
check "no branch kept with lib/util.txt deleted"                   [ ! -f "$T/data/pending/t" ]
