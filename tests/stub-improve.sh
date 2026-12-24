#!/usr/bin/env bash
# Stand-in for the claude CLI in the improve cases: answers by what the prompt asks for. $STUB_DIR/mode picks the story.
set -u
prompt=$(cat); mode=$(cat "$STUB_DIR/mode")
say() { jq -cn --argjson o "${1:-null}" --argjson t "$([ "$mode" = lazy ] && echo 2 || echo 20)" '{type: "result", num_turns: $t, subtype: "success", is_error: false, total_cost_usd: 0.1, permission_denials: [], session_id: "s", result: "done", structured_output: $o}'; }
case $prompt in
  "You look for real defects"*)
    [ "$mode" = silent ] && exit 1
    [ "$mode" = hang ] && { echo $$ > "$STUB_DIR/finder.pid"; sleep 60; exit 1; }
    # Only the first lens of the first round reports: one real defect and one whose test passes.
    if [ "$mode" != lazy ] && grep -q '^## Your lens: one' <<<"$prompt" && ! grep -q '^- Remove the bug' <<<"$prompt"; then
      echo 'check "no BUG file" [ ! -f "$SRC/runner/BUG" ]' > tests/cases/bug.sh
      echo 'check "sky is up" true' > tests/cases/bogus.sh
      f='{"promise":"p","harm":"h","cause":"c","scope":"runner/"}'
      say "$(jq -c '{findings: [. + {title: "Remove the bug", case: "bug"}, . + {title: "Bogus", case: "bogus"}]}' <<<"$f")"
    else say '{"findings":[]}'; fi ;;
  "You decide whether"*) say '{"flag":true,"reason":"real"}' ;;
  "You are one iteration"*)
    id=$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' <<<"$prompt" | head -n1)
    mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
    echo x >> "$STUB_DIR/impl"
    [ "$mode" = hangfix ] && { echo $$ > "$STUB_DIR/fixer.pid"; sleep 60; exit 1; }
    # "second" solves the defect only after the first run used up its four attempts.
    if [ -f runner/BUG ] && [ "$mode" != fails ] && { [ "$mode" != second ] || [ "$(wc -l < "$STUB_DIR/impl")" -gt 4 ]; }; then git rm -q runner/BUG; else echo "$RANDOM" > runner/try; git add -A; fi
    git commit -qm "$id change"; say ;;
  *) echo x >> "$STUB_DIR/review"
    # "followups": the first three reviews each file one more item.
    if [ "$mode" = followups ] && [ "$(wc -l < "$STUB_DIR/review")" -le 3 ]; then
      say '{"verdict":"fail","summary":"gap","findings":[{"title":"Close the gap","scope":"runner/","done_when":"d","detail":"d"}]}'
    # "blocked": the first review files an item whose Scope the fix will not stay in.
    elif [ "$mode" = blocked ] && [ "$(wc -l < "$STUB_DIR/review")" -le 1 ]; then
      say '{"verdict":"fail","summary":"gap","findings":[{"title":"Close the gap","scope":"docs/","done_when":"d","detail":"d"}]}'
    else say '{"verdict":"pass","summary":"fine","findings":[]}'; fi ;;
esac
