setup note-windows-data-path
# README: FACTORY_DATA is a machine-wide setting (environment or factory.local.env), and Windows is supported through
# Git Bash. A Windows user writes it the Windows way, C:\Users\...\factory-data, so the path holds backslashes.
# (Linux has no such path; a folder whose name holds a backslash stands in for it.)
if command -v cygpath >/dev/null 2>&1; then FACTORY_DATA=$(cygpath -w "$T/data")
else mkdir -p "$T/win\\data"; cp -r "$T/data/." "$T/win\\data/"; FACTORY_DATA=$T/win\\data; fi
export FACTORY_DATA
mkdir -p "$FACTORY_DATA/inbox"
printf 'Add a dark mode toggle to the header\n\n' > "$FACTORY_DATA/inbox/t.md"
plan triage_item ok review_pass
"$T/runner/dispatch.sh" t > "$LOG" 2>&1
check "the note was triaged into a queue item"      grep -q 'Add the thing' "$FACTORY_DATA/queue/t.md"
check "the note was not lost: triaged, or still in the inbox" \
  bash -c 'grep -q "Add the thing" "$1/queue/t.md" || grep -q "dark mode" "$1/inbox/t.md"' _ "$FACTORY_DATA"
