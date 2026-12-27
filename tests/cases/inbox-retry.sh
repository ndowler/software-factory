setup inbox-retry
mkdir -p "$T/data/inbox"
printf 'Add the thing to the page\n' > "$T/data/inbox/t.md"
# Triage fails (no network, rate limit): the CLI exits non-zero.
plan error
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
# The next dispatch, with the CLI back, must still see the note.
plan triage_item ok review_pass
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "note whose triage failed is triaged on the next dispatch" grep -q '^- \[.\] Add the thing' "$Q"
