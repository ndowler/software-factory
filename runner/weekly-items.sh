#!/usr/bin/env bash
# Weekly upkeep items: dependency bumps, promoting notes.md to checks, deleting dead code.
#   weekly-items.sh <repo>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
load_repo "${1:?usage: weekly-items.sh <repo>}"
lock_app 3600 || die "$REPO stayed busy for an hour; skipping this week"
wk=$(date +%G-W%V)
add_once() { grep -qxF "weekly:$wk:$1" "$DATA/seen/$REPO.txt" && return; append_item "$2" >/dev/null; echo "weekly:$wk:$1" >> "$DATA/seen/$REPO.txt"; }
if [ -f "$REPO_DIR/package.json" ]; then
  pm=npm lock=package-lock.json
  if [ -f "$REPO_DIR/pnpm-lock.yaml" ]; then pm=pnpm lock=pnpm-lock.yaml
  elif [ -f "$REPO_DIR/yarn.lock" ]; then pm=yarn lock=yarn.lock
  elif [ -f "$REPO_DIR/bun.lock" ]; then pm=bun lock=bun.lock
  elif [ -f "$REPO_DIR/bun.lockb" ]; then pm=bun lock=bun.lockb; fi
  add_once deps '{"title":"Bump outdated dependencies within their semver range","type":"maintenance","scope":"package.json, '$lock'","context":"Run '$pm' outdated; take minor and patch updates only. A major version bump is a decision: write it to .loop/BLOCKED instead.","done_when":"'$pm' outdated shows no wanted-version gaps; the verifier exits 0","proof":"'$pm' outdated output before and after, saved to .loop/artifacts/<id>/"}'
fi
add_once notes '{"title":"Turn notes.md entries into tests","type":"maintenance","scope":"notes.md, tests/","context":"For each entry a test can enforce, add a test under tests/ whose failure message names the fix, then delete the entry. Leave entries that need judgment.","done_when":"each removed entry has a new test that fails when the rule is broken; the verifier exits 0","proof":"the verifier output and a list of entries removed and tests added","ambiguous":true}'
add_once deadcode '{"title":"Delete unused exports, components and files","type":"maintenance","scope":"src/","context":"Only delete code with no import, route or content reference anywhere in the repo. Do not refactor what is used.","done_when":"the verifier exits 0 and the build output lists the same pages as before","proof":"the list of deleted items with the grep that shows each has no reference"}'
