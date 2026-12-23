setup weekly
"$T/runner/weekly-items.sh" t > "$LOG" 2>&1 && "$T/runner/weekly-items.sh" t >> "$LOG" 2>&1
check "weekly upkeep: 2 items, no npm item"     [ "$(grep -c '^- \[ \]' "$Q")" = 2 ]
touch "$R/package.json"; rm -f "$T/data/seen/t.txt"; : > "$Q"
"$T/runner/weekly-items.sh" t > "$LOG" 2>&1
check "weekly deps item only for npm repos"      [ "$(grep -c '^- \[ \]' "$Q")" = 3 ]
