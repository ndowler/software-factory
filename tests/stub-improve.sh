#!/usr/bin/env bash
# Stand-in for the claude CLI in the improve cases: answers by what the prompt asks for. $STUB_DIR/mode picks the story.
set -u
prompt=$(cat); mode=$(cat "$STUB_DIR/mode")
say() { jq -cn --argjson o "${1:-null}" '{type: "result", subtype: "success", is_error: false, total_cost_usd: 0.1, permission_denials: [], session_id: "s", result: "done", structured_output: $o}'; }
case $prompt in
  "You look for real defects"*)
    [ "$mode" = silent ] && exit 1
    # Only the first lens of the first round reports: one real defect and one whose test passes.
    if grep -q '^## Your lens: one' <<<"$prompt" && ! grep -q '^- Remove the bug' <<<"$prompt"; then
      echo 'check "no BUG file" [ ! -f "$SRC/runner/BUG" ]' > tests/cases/bug.sh
      echo 'check "sky is up" true' > tests/cases/bogus.sh
      f='{"promise":"p","harm":"h","cause":"c","scope":"runner/"}'
      say "$(jq -c '{findings: [. + {title: "Remove the bug", case: "bug"}, . + {title: "Bogus", case: "bogus"}]}' <<<"$f")"
    else say '{"findings":[]}'; fi ;;
  "You decide whether"*) say '{"flag":true,"reason":"real"}' ;;
  "You are one iteration"*)
    id=$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' <<<"$prompt" | head -n1)
    mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/proof.txt"
    if [ "$mode" = fixes ]; then git rm -q runner/BUG; else echo "$RANDOM" > runner/try; git add -A; fi
    git commit -qm "$id change"; say ;;
  *) say '{"verdict":"pass","summary":"fine","findings":[]}' ;;
esac
