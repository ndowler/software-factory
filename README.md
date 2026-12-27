# Software Factory

A bash loop around `claude -p` that works through a queue of small coding tasks, one fresh agent per task. A script,
not the agent, decides what counts as done: it reruns your repo's own checks, rejects changes to protected files or
outside the task's stated scope, and requires saved proof. A second, read-only agent then reviews the diff, and its
findings join the queue as new tasks. Work lands on a branch for you to review,
and every run is logged with its cost and a named stop reason.

## Who decides when a task is done?

```mermaid
flowchart LR
  Q[Approved task] --> A[Fresh agent]
  A --> V{Script checks scope, tests and proof}
  V -->|Pass| R[Read-only review]
  V -->|Fail| S[Stop and record why]
  R -->|Findings| Q2[New tasks]
  R --> H[Human reviews branch]
```

[Follow the first live task](DECISIONS.md) · [Inspect the test harness](tests/test.sh) · [How a run decides](#how-a-run-decides)

**What is proven.** The main runner paths are tested against a stub in place of the `claude` CLI. `DECISIONS.md` also
records one live end-to-end item on Nov 15, 2026 ($0.11 to implement, $0.36 to review), after two live probes that
failed and led to fixes. On Dec 22-23, 2026 the self-improvement loop ran on this repo (12 rounds, about $134): 83
defects fixed, each with a test that failed before the fix. **What is not.** That loop was stopped by hand while it still
found five or six defects a round, so expect more. The judges are uncalibrated, no benchmark tasks have been picked, and
the weekly self-improvement job is switched off. See [Phase status](#phase-status).

**Run the tests** (no tokens, no `claude` login; needs bash, `git` and `jq`; on Windows use Git Bash):

```bash
git clone https://github.com/ndowler/software-factory.git factory
cd factory
bash tests/test.sh
```

Plan: `software-factory-plan.md` (Nov 15, 2026). Choices made while building it: `DECISIONS.md`.

You keep three gates: what enters the queue (the `agent-ready` label, your inbox notes), what merges into a
product repo (one PR per run), and what merges here (branches from `runner/improve.sh`).

## Before you run it

- Code written by agents runs (`VERIFY`, `PROOF`, `npm run ...`) as your user, with no sandbox. Use a
  machine or account you can afford to lose.
- Issue text is untrusted input to a model. Read an issue before you give it the `agent-ready` label.
- `.factory/config.env` is a shell script. `factory init` sources an existing one, so read it first in a repo you didn't write.
- You need bash 4+ and GNU tools (`sed`, `date`, `timeout`).

## Quick start

One install serves every repo. Put the factory anywhere (`C:\factory`, `~/factory`, or inside a repo as a
submodule) and put its `bin/` on your PATH. On Windows `bin/factory.cmd` runs it from PowerShell or cmd through
Git Bash; it needs Git for Windows, `jq`, and the `claude` CLI logged in.

```powershell
git clone https://github.com/ndowler/software-factory.git C:\factory
[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path', 'User') + ';C:\factory\bin', 'User')
```

```bash
cd ~/code/my-app
factory init                      # plug this repo in: detects its verify command, writes .factory/config.env
factory note "Add a dark mode toggle to the header"
factory dispatch my-app           # triage the note into an item, then run it
factory status                    # every app: open / blocked / done items, inbox, running, waiting for review
```

`init` finds the verifier from npm/pnpm/yarn/bun scripts (lint, typecheck, check, test; else build), uv or pytest,
cargo, go, `make test` or `scripts/verify.sh`; apps in subfolders (`backend/`, `frontend/`) are each verified from
their folder; with nothing else it falls back to a syntax check of tracked JS, Python and shell files and says so.

Inside a plugged-in repo (or any subfolder or worktree of it) commands pick the app from where you are;
elsewhere pass its name (`factory run my-app`, `factory note -a my-app "..."`). Commit `.factory/config.env`
with the repo so the next machine only needs `factory init`. `factory` alone prints every command.

Each app gets its own queue, its own lock and its own git worktree under `$FACTORY_DATA/worktrees/<app>`.
Runs never touch your checkout: keep working with uncommitted changes while the factory runs, and review its
`factory/<run-id>` branch from your own checkout (branches are shared). Different apps run at the same time.

### Schedule it

- Anywhere: `factory watch` in a spare terminal dispatches every 20 minutes (`factory watch 5` for 5).
- Linux: `cron/crontab`.
- Windows Task Scheduler (every 20 minutes):
  `schtasks /create /sc minute /mo 20 /tn factory /tr "C:\factory\bin\factory.cmd dispatch"`

Machine-wide settings (`FACTORY_DATA`, `FACTORY_AUTH`, `FACTORY_AUTH_ENV`, `NOTIFY_CMD`) go in
`factory.local.env` next to this README (git-ignored) instead of environment variables.

## Layout

| Path | Job |
| --- | --- |
| `bin/factory` | The one command: `init`, `status`, `note`, `queue`, `run`, `dispatch`, `watch`, `resume`, `remove` |
| `runner/agent.sh` | The only file that knows the `claude` CLI and its flags |
| `runner/run.sh` | One run on one repo: route, launch, guard, verify, review, record, stop with a name |
| `runner/review.sh` | Fresh-context review, read-only tools, verdict through `--json-schema` |
| `runner/triage.sh` | Raw input to a queue item, or to `needs-human.md` |
| `runner/dispatch.sh` | Cron entry: intake (inbox, `agent-ready` issues, Dependabot), then a run if work is open |
| `runner/nightly.sh` | Verifies the default branch (red becomes the top item) and runs `NIGHTLY` slow checks |
| `runner/weekly-items.sh` | Weekly upkeep items: dependency bumps, notes to tests, dead code |
| `runner/judge.sh`, `judges/` | Phase 6: one prompt per failure mode, results in `scores.jsonl`; `judges/calibrate.sh` vs your grades |
| `bench/` | Phase 7: `replay.sh` past tasks across configs, `report.sh` tables and `--gate` |
| `runner/improve.sh` | Phase 8: the factory fixes itself. Rounds of finding defects with failing tests, fixing them on a clone, and starting over, until two rounds in a row are clean or the dollar cap (`IMPROVE_USD`, default 25) is reached |
| `reports/weekly.sh` | Rework rate, cost per item by model, cost per PR, verification share, stop reasons |
| `routing.json` | Item type to model, effort, budget; the escalation ladder; role models |
| `<repo>/.factory/config.env` | Per app, written by `factory init`: base branch, verify and proof commands, allowlist, caps, run window. Always protected from agents |
| `repos/<name>.env` | Same settings plus `REPO_DIR`, kept in this repo (the pilot uses it) |
| `prompts/` | `PROMPT.md` (per item), `REVIEW.md`, `TRIAGE.md`, `ITEM_TEMPLATE.md`; for `improve.sh`: `FIND.md`, `ADMIT.md`, `lenses.txt` |
| `cron/crontab` | Schedules: dispatch every 20 min (one lock per app), nightly, weekly |
| `tests/test.sh`, `tests/cases/` | One file per promise, run in parallel against a stub CLI; no tokens. `bash tests/test.sh <case>` runs one |

Run data stays out of git, in `$FACTORY_DATA` (default `~/factory-data`):
`queue/<repo>.md`, `inbox/<repo>.md`, `needs-human.md`, `runs/<run-id>/items/<item>/` (prompts, result JSON,
verifier logs, diff, artifacts, review), `runs.jsonl`, `scores.jsonl`, `bench.jsonl`, `reports/`,
`notifications.log`, `pending/<app>` (branch awaiting your review), `paused/<app>` (`factory resume <app>`),
`apps/<app>` (the path of each plugged-in repo), `worktrees/<app>`, `locks/<app>`.

## How a run decides

For each open item, best type rank first (red, bug, finding, maintenance, feature):

1. Route from `routing.json` by `type:` (a `model:` line overrides; Fable only from that line).
2. One `claude -p` call through `agent.sh`: pinned model ID, explicit effort, `acceptEdits`,
   `--permission-prompts none`, exact allowlist, per-item `--max-budget-usd`, wall-clock timeout, JSON out.
3. Read the result: exit code, `is_error`, `permission_denials`, `total_cost_usd`, `subtype`.
4. Drop uncommitted leftovers, so only committed work is judged. If the verifier passes after rewriting tracked files (`eslint --fix`, `prettier --write`), those edits are committed too, so the branch passes the check.
5. Guards: `.loop/BLOCKED` stops the run; the guards judge the committed diff since the item started, so
   uncommitted edits are dropped rather than stopping the run. Any committed change to `PROTECT` paths or to
   an existing file under `PROTECT_EXISTING`, or outside the item's `Scope:`, reverts the item and stops the run. `PROTECT` and `PROTECT_EXISTING` are space-separated; a value containing a newline is split on newlines instead, so paths may contain spaces. `factory init` also adds colocated tests that are already committed (`*_test.go`, `*.test.*`, `*.spec.*`, nested `__tests__/`) to `PROTECT_EXISTING`.
   `Scope:` paths are separated by commas or spaces. A path covers itself and everything under it (`src/auth.ts` does not
   cover `src/auth.tsx`), `*` matches anything, a path with a space goes in backticks, and everything after "Do not
   touch" is forbidden.
   A commit that changes the `scripts` object of any `package.json` is also a protected-path change (stops the run `GUARD_PROTECTED` with `package.json(scripts)`), because VERIFY runs those scripts. Nothing switches this off; an operator who wants a script changed must make that change by hand.
   Then run the verifier yourself and require saved proof in `.loop/artifacts/<id>/`.
6. Pass: fresh-context review (findings become `finding` items), optional judges, tick the item, record a row. A review
   that returns no verdict leaves the item open and stops the run.
   Fail: feed the failure into the next attempt one rung up (`sonnet` goes to `opus:medium`, then `high`,
   `xhigh`). Two attempts with no commit, or the ladder's end, marks the item `[!]` and stops `NO_PROGRESS`.
7. Stop on `SUCCESS`, `ITEM_CAP` (10 items), budget, iteration cap, or any named failure. The branch
   `factory/<run-id>` keeps only items that passed. With `PUSH=1` it becomes a PR. If a run is killed outright (power loss, OOM), the next dispatch cuts its branch back to the last passed item and reports that branch for review. The killed item's unfinished work is saved first to `$FACTORY_DATA/killed/<time>-<app>.patch`.

## Set up on a Linux host

1. Non-root user `factory`; `git`, `jq`, `gh`, `node`, `claude`, `flock`, `timeout`; chromium for screenshots.
2. `git clone https://github.com/ndowler/software-factory.git ~/factory`, and clone each product repo to `$FACTORY_CODE/<name>` with git user name and email set.
3. Auth in one file (`FACTORY_AUTH_ENV`), mode 600. `FACTORY_AUTH` picks the login:
   - `oauth` (default): the Claude subscription. Run `claude setup-token` once and put
     `CLAUDE_CODE_OAUTH_TOKEN=...` in the file (or `claude login` as the `factory` user). The runner unsets
     `ANTHROPIC_API_KEY` for agents in this mode, so a stray key never bills the API.
   - `api`: set `FACTORY_AUTH=api` and `ANTHROPIC_API_KEY=...` in the file. Needed for `AGENT_BARE=1` (`--bare`).

   Read Anthropic's support article on `claude -p` billing before a long run.
4. A git token scoped to the one repo that cannot push to the default branch; branch protection with required
   checks; egress limited to the npm registry, GitHub, the Anthropic API and Google Fonts (the site's OG
   images fetch a font at build time).
5. `factory test`, then edit paths in `cron/crontab` and install it.

## Day to day

- Add work: `factory note "..."`, label an issue `agent-ready`, or add an item by hand with `factory queue`
  (format: `prompts/ITEM_TEMPLATE.md`).
- Review: open the run's artifacts first, the diff second, then merge the PR (or delete the local branch when
  `PUSH=0`, or when a `PUSH=1` push or PR failed and no PR exists). The dispatcher starts the next run only after that.
- Answer: `needs-human.md`, items marked `[!]` (fix the item, set it back to `[ ]`), paused apps (`factory status`
  says why; `factory resume` after the fix).
- Supervised start: `MAX_ITERS=1 factory run personalwebsite`, read every diff, ten times, before cron.

## Phase status

| Phase | State |
| --- | --- |
| 0 Scope | Done: pilot personalwebsite, this repo |
| 1 Inner loop | Done in personalwebsite: `scripts/verify.sh`, `scripts/proof.sh`, tests, lint rules from notes |
| 2 Runner | Built and stub-tested; gate is your ten supervised iterations |
| 3 Review | Built; gate is a planted bug the tests miss |
| 4 Intake | Built; gate is a labelled issue becoming a PR with `PUSH=1` |
| 5 Records | Built; collect a full week before Phase 6 |
| 6 Scores | Judges built, off (`JUDGES=1` enables); calibrate against 20 hand grades first |
| 7 Benchmark | Replay and gate built; you pick 9 to 12 tasks into `bench/tasks/` |
| 8 Self-improvement | Built and run by hand; it fixes defects a test can show and never edits prompts, routing or judges. Cron line commented out: a run can cost its whole cap |
| 9 Scale | Not built: add lanes only when the weekly report shows low rework |
