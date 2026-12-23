#!/usr/bin/env bash
# Exercises the factory against a stub CLI in throwaway repos. Spends no tokens. Cases run in parallel.
#   bash tests/test.sh [case-name ...]      default: every file in tests/cases/ (JOBS=n sets how many at once)
set -uo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [ $# -gt 0 ]; then cases=("$@"); else cases=("$here"/cases/*.sh); cases=("${cases[@]##*/}"); fi
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
run_case() {
  local n=${1%.sh}
  # Through a pipe, so code under test that opens /dev/stderr cannot truncate the log.
  timeout 300 bash -c '. "$1/lib.sh"; . "$1/cases/$2.sh"; echo "end $((pass + fail))"' case "$here" "$n" 2>&1 | tr -d '\0' > "$out/$n"
  # A case that dies early, does not exist or checks nothing must not count as a pass.
  grep -aq '^end [1-9]' "$out/$n" || echo "FAIL $n: did not finish, or checked nothing" >> "$out/$n"
}
export -f run_case; export here out
cpus=$(nproc 2>/dev/null || echo 4); [ "$cpus" -le 8 ] || cpus=8
printf '%s\0' "${cases[@]}" | xargs -0 -P "${JOBS:-$cpus}" -I{} bash -c 'run_case "$1"' _ {}
cat "$out"/* | grep -av '^end '
pass=$(cat "$out"/* | grep -ac '^ok ') fail=$(cat "$out"/* | grep -ac '^FAIL ')
echo "$pass passed, $fail failed"
[ "$fail" = 0 ] && [ "$pass" -gt 0 ]
