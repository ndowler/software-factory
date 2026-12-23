# A batch written before the .triaging marker existed still holds its notes. Its note was put back and triaged
# under a later batch's key; the first dispatch after upgrade must not queue it again.
setup note-legacy-batch
old=$T/data/inbox/processed/20260101-000000-t
mkdir -p "$old"
echo 'Add the thing to the page' > "$old/inbox.md"
echo 'Add the thing to the page' > "$old/note-1.txt"
echo '- [ ] Add the thing to the page' >> "$Q"
(cd "$R" && git branch -q factory/hold)
mkdir -p "$T/data/pending"; echo factory/hold > "$T/data/pending/t"
plan triage_item triage_item
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "an old-batch note is not queued again" [ "$(grep -c '^- \[ \] Add the thing' "$Q")" = 1 ]
check "an old-batch note is not put back in the inbox" [ ! -s "$T/data/inbox/t.md" ]
