setup run-id-taken
# Runs that start in the same second must not share an id: the branch would exist already, and GIT_ERROR pauses the app.
for i in 0 1 2 3; do
  id=$(date -d "+$i seconds" +%Y%m%d-%H%M%S)-t; mkdir -p "$T/data/runs/$id"; git -C "$R" branch "factory/$id"
done
item "Fix bug" bug
plan ok review_pass
run
check "a run whose id is taken picks another"  stop_is SUCCESS
