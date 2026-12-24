#!/usr/bin/env bash
# Stand-in for the claude CLI: pops the next scenario from $STUB_DIR/plan and acts it out in the cwd.
set -u
echo "$*" >> "$STUB_DIR/calls.log"
prompt=$(cat)
scenario=$(head -n1 "$STUB_DIR/plan"); sed -i 1d "$STUB_DIR/plan"
id=$(sed -n 's/^## Item \([0-9a-f]*\).*/\1/p' <<<"$prompt" | head -n1)
n=$(wc -l < "$STUB_DIR/calls.log")
ok() { printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":%s,"permission_denials":[],"session_id":"s%s","result":"done"%s}\n' "${2:-0.5}" "$n" "${1:-}"; }
proof() { mkdir -p ".loop/artifacts/$id"; echo ok > ".loop/artifacts/$id/verify.txt"; }
commit() { git add -A && git commit -qm "$id stub change" > /dev/null 2>&1; }
case $scenario in
  ok)          echo "$n" > "src/f$n.txt"; proof; commit; ok ;;
  break)       touch src/BROKEN; proof; commit; ok ;;
  fix)         rm -f src/BROKEN; proof; commit; ok ;;
  stillbroken) echo "$n" > "src/f$n.txt"; proof; commit; ok ;;
  nocommit)    ok ;;
  noproof)     echo "$n" > "src/f$n.txt"; commit; ok ;;
  proofonly)   proof; ok ;;
  uncommitted) echo "$n" > "src/f$n.txt"; proof; ok ;;
  deny)        printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"permission_denials":[{"tool_name":"Bash"}]}\n' ;;
  error)       printf '{"type":"result","subtype":"error_during_execution","is_error":true,"total_cost_usd":0.1}\n'; exit 1 ;;
  capped)      printf '{"type":"result","subtype":"error_max_budget_usd","is_error":true,"total_cost_usd":2}\n'; exit 1 ;;
  blocked)     mkdir -p .loop; echo "Which color should the badge use?" > .loop/BLOCKED; ok ;;
  verify)      echo "true" >> scripts/verify.sh; proof; commit; ok ;;
  scope)       echo x > other.txt; proof; commit; ok ;;
  edittest)    echo "# more" >> tests/a.test; proof; commit; ok ;;
  addtest)     echo "$n" > "tests/new$n.test"; echo "$n" > "src/f$n.txt"; proof; commit; ok ;;
  review_pass) ok ',"structured_output":{"verdict":"pass","summary":"fine","findings":[]}' 0.3 ;;
  review_fail) ok ',"structured_output":{"verdict":"fail","summary":"edge case","findings":[{"title":"Handle the empty case","scope":"src/","done_when":"scripts/verify.sh exits 0","detail":"empty input crashes"}]}' 0.3 ;;
  judge)       ok ',"structured_output":{"flag":false,"reason":"no issue"}' 0.01 ;;
  triage_item) ok ',"structured_output":{"decision":"item","reason":"clear","title":"Add the thing","type":"bug","scope":"src/","done_when":"scripts/verify.sh exits 0","proof":"verifier output"}' 0.05 ;;
  triage_empty) ok ',"structured_output":{"decision":"item","reason":"vague","title":"Do it"}' 0.05 ;;
  triage_human) ok ',"structured_output":{"decision":"needs-human","reason":"needs a design choice"}' 0.05 ;;
  *) echo "stub: no scenario left (got '$scenario')" >&2; exit 3 ;;
esac
