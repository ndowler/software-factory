# Decisions

One line of reasoning each. From the plan unless marked "build".

- **No platform.** Bash plus cron in a Linux container; the payoff of a platform starts at about 10+ engineers.
- **Own repo.** Build: Nick chose a standalone repo over extending an existing private one.
- **Pilot is personalwebsite.** Build: Nick's choice. It had no tests or lint, so Phase 1 added them first.
- **Order: checks, runner, review, intake, records, scores, benchmark, self-improvement, lanes.** Automating rework makes more rework.
- **Sonnet 5.5 medium for scoped items, Opus 5.5 for ambiguous ones.** Starting table; Phase 7 replaces it.
- **Failed Sonnet item goes to Opus medium, then high, then xhigh.** Sonnet at high costs about what Opus does.
- **Fable 5.2 only by an item's `model:` line.** In `-p` it bills usage credits with no prompt; `agent.sh` refuses it otherwise.
- **The queue lives in `$FACTORY_DATA`, not the product repo.** Build: runs happen on branches, so a checkbox in the repo would stay unticked on the base branch until merge and the dispatcher would redo the item.
- **The script ticks items, not the agent.** Build: "a script decides done" includes the bookkeeping.
- **Items need a `Scope:` line.** Build: without it the scope guard cannot run, so the runner blocks the item instead of guessing.
- **A failed or guarded item is reverted to where it started.** Build: the branch only ever holds items that passed, so any stop can still open a PR.
- **Missing proof fails an attempt.** Plan Phase 6 lists "saved no artifact" as a deterministic check for `run.sh`.
- **Hitting the per-item budget, turn or clock cap escalates; other agent errors pause the repo.** Build: a cap is a sizing problem, an error is infrastructure.
- **One PR per run, at most 10 items; next run waits for review.** Keeps review from piling up at one person.
- **Review runs per item on Opus 5.5 high.** Build: per-item verdicts feed Phase 5 records; expect verification to dominate spend.
- **Triage cannot pick a model.** Build: it can only mark an item ambiguous (Opus); Fable stays a human decision.
- **Prompt goes in on stdin.** Build: diffs in review prompts overflow the argument limit.
- **`CLAUDE.md` passed with `--append-system-prompt-file` now.** Ready for `--bare` becoming the `-p` default.
- **LLM judges only for what checks cannot catch.** Four starting judges, off until calibrated against hand grades.
- **Improve agent tries a check before a prose change, and must pass `tests/test.sh`.** You merge after `bench/report.sh --gate`.
- **Personalwebsite: ESLint flat config with typescript-eslint strict and eslint-plugin-astro; node:test, no Vitest.** Build: node:test is built in; lint was needed for import-boundary and draft-filter rules.
- **Flags confirmed on CLI 2.1.296 (Nov 15).** Build: one Haiku call with `--permission-mode dontAsk --permission-prompts none --json-schema --append-system-prompt-file --max-budget-usd` returned `structured_output`, $0.005.
- **Prompt lists the exact allowed commands; the script saves the verifier log as proof.** Build: live probe 1 (Nov 15) ran `cd ...; bash scripts/verify.sh > file` on its first call, was denied, and the run stopped `PERMISSION_DENIED` ($0.20). Probe 3 passed end to end: $0.11 implement, $0.36 review.
- **Setup failure is `SETUP_ERROR`, not `GIT_ERROR`.** Build: probe 2 hit an `npm ci` EPERM caused by an orphaned `astro preview`; personalwebsite `scripts/proof.sh` now runs node directly and refuses a port that is already serving.
- **A SETUP failure on a tree the attempt changed escalates; one on an unchanged tree is infrastructure and stops `SETUP_ERROR`.** Review of 845c81f2: compare `HEAD^{tree}` with the tree of the last passing SETUP.

## Nov 16, 2026: plug-in apps, worktrees, per-app locks

- Any repo plugs in with `factory init`: config lives in the repo (`.factory/config.env`), the registry in
  `$FACTORY_DATA/apps/<app>`. `repos/*.env` still works. `.factory/` is always a protected path.
- Runs work in `$FACTORY_DATA/worktrees/<app>`, never in your checkout, so a dirty checkout no longer stops a run.
  The worktree ends detached so it never holds a branch you want. `.loop/` goes in `.git/info/exclude`.
- One lock per app (`mkdir`, since Git for Windows has no `flock`; a dead pid frees it). Dispatch serves apps in
  parallel; the old global `flock` in the crontab is gone. The daily cap still sums spend across all apps.

