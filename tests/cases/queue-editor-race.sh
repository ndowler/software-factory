# README "Day to day": add an item by hand with `factory queue` (opens the queue in $VISUAL), and add work with
# `factory note`, which a scheduled dispatch triages into the queue. The person has the queue open in an editor
# when the scheduler's dispatch fires (factory watch / cron every 20 minutes) and triages their phone note.
# They then save their hand-written item. The triaged note must not vanish: once the dispatches are done, the
# queue holds both the person's item and the item made from the note.
setup queue-editor-race
item "Existing bug" bug
"$T/bin/factory" note -a t "Add the thing to the page" > "$LOG" 2>&1
# A branch awaiting review, so dispatch only does intake and never starts a run.
(cd "$R" && git branch -q factory/hold)
mkdir -p "$T/data/pending"; echo factory/hold > "$T/data/pending/t"
plan triage_item triage_item
# An editor: loads the file, the scheduler's dispatch fires while it is open, then it writes its buffer back.
cat > "$T/stub/editor.sh" <<EOF
#!/usr/bin/env bash
buf=\$(cat "\$1")
( unset FACTORY_LOCK_HELD; "$T/runner/dispatch.sh" t ) >> "$LOG" 2>&1
printf '%s\n\n- [ ] Hand added item\n  - type: feature\n  - Scope: src/\n' "\$buf" > "\$1"
EOF
chmod +x "$T/stub/editor.sh"
VISUAL=$T/stub/editor.sh "$T/bin/factory" queue t >> "$LOG" 2>&1
# The next scheduled dispatch.
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "the person's hand-added item is in the queue" grep -q '^- \[ \] Hand added item' "$Q"
check "the note triaged while the editor was open is still in the queue" grep -q '^- \[ \] Add the thing' "$Q"
