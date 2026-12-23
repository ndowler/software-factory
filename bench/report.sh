#!/usr/bin/env bash
# Phase 7: pass rate and mean cost per config and task size, from bench.jsonl.
#   bench/report.sh [label]                   table for one label (default: all)
#   bench/report.sh --gate <base> <new>       exit 1 if any config's pass rate dropped from base to new
set -euo pipefail
. "$(dirname "$0")/../runner/lib.sh"
f=$DATA/bench.jsonl
[ -s "$f" ] || die "no benchmark rows in $f"
if [ "${1:-}" = --gate ]; then
  # Not "tee /dev/stderr": it truncates a log that stderr is redirected to, and fails when the user may not reopen it.
  out=$(jq -rs --arg b "$2" --arg n "$3" '
    def rate(l): map(select(.label == l)) | group_by(.config) | map({key: .[0].config, value: ((map(select(.pass)) | length) / length)}) | from_entries;
    rate($b) as $B | rate($n) as $N
    | [$B | keys[] | select($N[.] != null and $N[.] < $B[.]) | "\(.): \($B[.]) -> \($N[.])"]
    | if length > 0 then ("REGRESSION\n" + join("\n")) else "no regression" end' "$f")
  echo "$out" >&2
  grep -q '^no regression' <<<"$out"
  exit
fi
jq -rs --arg l "${1:-}" '
  map(select($l == "" or .label == $l))
  | "| Label | Config | Size | Pass | Mean cost |", "|---|---|---|---|---|",
    (group_by([.label, .config, .size])[] | "| \(.[0].label) | \(.[0].config) | \(.[0].size) | \(map(select(.pass)) | length)/\(length) | $\(map(.cost_usd) | add / length * 100 | round / 100) |")' "$f"
