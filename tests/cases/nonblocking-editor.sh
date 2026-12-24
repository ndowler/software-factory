setup nonblocking-editor
# An editor that returns at once (code without --wait) is still open on the copy: say so and keep that copy.
item "Existing bug" bug
printf '#!/usr/bin/env bash\necho "$1" > "%s/opened"\n' "$T" > "$T/stub/editor.sh"; chmod +x "$T/stub/editor.sh"
VISUAL=$T/stub/editor.sh "$T/bin/factory" queue t > "$LOG" 2>&1
check "the person is told their editor did not wait"  grep -q 'wait' "$LOG"
check "the copy their editor has open is kept"        [ -f "$(cat "$T/opened")" ]
check "the queue is unchanged"                        grep -q '^- \[ \] Existing bug' "$Q"
