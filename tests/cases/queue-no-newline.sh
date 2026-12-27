# README: add an item by hand with `factory queue` (opens $EDITOR). Many editors (VS Code, Notepad) save without a
# final newline. The next item that triage or review appends must still be its own item, not glued onto the last
# line of the hand-written one, where it is no item at all and the note that made it is already marked seen.
setup queue-no-newline
printf -- '- [ ] Fix the header\n  - type: bug\n  - Scope: src/\n  - Done when: verifier exits 0' > "$Q"
"$T/bin/factory" note -a t "Add the thing to the page" > "$LOG" 2>&1
plan triage_item ok review_pass ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "a triaged note becomes its own queue item"  grep -q '^- \[.\] Add the thing' "$Q"
check "the hand-written item keeps its last line"  grep -qx '  - Done when: verifier exits 0' "$Q"
