setup note-paragraphs
# bin/factory: "factory note [-a app] <text>   a plain-language request; triage turns it into a queue item".
# A request piped in on stdin often has more than one paragraph; it is still one request.
F=$T/bin/factory
printf 'Add a dark mode toggle to the header.\n\nIt must remember the choice in localStorage.\n' | "$F" note -a t > "$LOG" 2>&1
"$F" status >> "$LOG" 2>&1
check "status counts one inbox note"              bash -c "grep -Eq '^t +[0-9]+ +[0-9]+ +[0-9]+ +1 ' '$LOG'"
# Hold the run back (a branch waits for review), so only intake happens.
mkdir -p "$T/data/pending"; echo main > "$T/data/pending/t"
plan triage_item triage_item
"$T/runner/dispatch.sh" t >> "$LOG" 2>&1
check "one note is triaged once, into one item"   [ "$(grep -c '^  - from: inbox:' "$Q")" = 1 ]
