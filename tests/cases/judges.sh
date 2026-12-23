setup judges
item "Fix bug" bug
plan ok review_pass judge judge judge judge
JUDGES=1 run
check "four judges score the item"               [ "$(wc -l < "$T/data/scores.jsonl")" = 4 ]
