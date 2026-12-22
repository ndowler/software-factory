#!/usr/bin/env bash
# Phase 6 gate: compare judge flags with your hand grades before acting on any judge.
#   judges/calibrate.sh [grades-file]      default $FACTORY_DATA/grades.jsonl
# Grades file: one JSON object per line, {"item": "<id>", "judge": "<judge name>", "flag": true|false}.
set -euo pipefail
. "$(dirname "$0")/../runner/lib.sh"
grades=${1:-$DATA/grades.jsonl}
[ -s "$grades" ] || die "no hand grades in $grades"
jq -rn --slurpfile g "$grades" --slurpfile s "$DATA/scores.jsonl" '
  ($s | map({key: "\(.item)/\(.judge)", value: .flag}) | from_entries) as $j
  | $g | group_by(.judge)[]
  | (map(select($j["\(.item)/\(.judge)"] != null))) as $both
  | ($both | map(select($j["\(.item)/\(.judge)"] != .flag)) | length) as $dis
  | "\(.[0].judge): \($both | length) graded, \($dis) disagreements\(if $dis > 2 then "  <- rewrite this judge before acting on it" else "" end)"'
