setup tab-indented-item
# prompts/ITEM_TEMPLATE.md: items can be added "by hand". Markdown editors (Obsidian, VS Code with tabs) indent
# nested list lines with a tab. The item below has a Scope line, so it must not be blocked for lacking one.
printf -- '- [ ] Add the thing\n\t- type: feature\n\t- Scope: src/\n\t- Done when: scripts/verify.sh exits 0\n\n' > "$Q"
plan ok review_pass
run
check "a tab-indented Scope line is read: the item is not blocked for lacking one" bash -c "! grep -q 'no Scope: line' '$Q'"
check "the item is done"                                                          grep -q '^- \[x\] Add the thing' "$Q"
