# Software Factory Build Plan

Nov 15, 2026 · for Nick

## Bottom line

Build the factory as a small repo of scripts around the bash loop you already run, on a Linux host, in nine phases. Each phase ends with a gate you can check, and the next phase waits until it passes. The order is the main decision: fix the checks before automating, automate before measuring, and measure before letting agents change the factory.

"Factory" here means five things:

- **One queue.** Every source of work adds items to it; only a dispatcher starts work.
- **Agents do the middle.** They triage, implement and produce proof, one item per fresh context.
- **A script decides "done".** Your verifier, never the model's closing message.
- **Every run is recorded and scored.** Cost, outcome and failure modes per item.
- **The factory is code.** Prompts, routing, judges and benchmarks live in git, so an agent can propose a change and a benchmark can test it.

You keep three gates: what enters the queue, what merges into a product repo, and what merges into the factory repo.

## Decisions made from your two documents

| Question | Choice | Reason |
| --- | --- | --- |
| Buy a platform? | No. Bash loop plus cron in a Linux container | Lloyd puts the payoff at about 10+ engineers; the loop gives fresh context and an exit decision in your own code |
| Where the factory lives | One factory repo, separate from product repos | What merges into the factory is a separate gate |
| Build order | Checks, runner, review, intake, records, scores, benchmark, self-improvement, lanes | Automating a loop that produces rework produces more rework |
| Default routing | Sonnet 5.5 at `medium` for well-scoped items, Opus 5.5 at `medium` for ambiguous ones | The report's starting table; your own benchmark replaces it in Phase 7 |
| Fable 5.2 | Off the routing table. Only by a `model:` tag you wrote | In `-p` it bills usage credits with no consent prompt |
| Specs | A verification target (`SPEC.md` plus command-based acceptance criteria), not the main artifact | Lloyd uses them this way; Pocock's code got worse when specs led |
| LLM judges | Only for failure modes a deterministic check cannot catch | Tan's order: structure, checks, verification, prose last |
| Self-improvement | An agent proposes, with counts. It must try a check before a prose change. You merge after the benchmark passes | Lloyd's example fix is a prompt edit; the report treats prose as the last resort, so checks go first |
| Harness lock-in | One wrapper script holds the CLI call and flags | Models, flags and the `--bare` default are all moving |
| PR shape | One branch and one PR per run, one commit per item, ten items at most | Keeps review from piling up at one person |

## Phase map

| Phase | You end with | Gate to move on |
| --- | --- | --- |
| 0. Scope | Pilot repo chosen, factory repo laid out | Layout committed |
| 1. Inner loop | A fast verifier and proof script on the pilot repo | Verifier fails when you break something on purpose |
| 2. Runner | `run-punchlist.sh` upgraded to 5.5-era settings | Ten supervised iterations, every stop named |
| 3. Review | Fresh-context review and a merge gate | A planted bug the tests miss gets flagged |
| 4. Intake | Queue, triage, dispatcher, scheduled jobs | A labelled issue becomes a PR with no terminal |
| 5. Records | One row per item, weekly report | You can state cost per item by model |
| 6. Scores | Judges over every run | Judges match your hand grades |
| 7. Benchmark | Routing set from your own tasks | `routing.json` changed by data |
| 8. Self-improvement | Factory PRs with evidence | First factory PR merged without a benchmark regression |
| 9. Scale | Parallel lanes, second repo | Rework rate stays low after adding a lane |

## Phase 0: Scope

1. **Pick one pilot repo.** Choose a TypeScript app that already has tests and a build. Leave greenfield apps for later; a loop on an empty repo invents the architecture for you.
2. **Lay out the factory repo.** The target layout:

   ```
   factory/
     runner/agent.sh        # the only file that knows the CLI and its flags
     runner/run.sh          # the loop (today's run-punchlist.sh)
     runner/review.sh       # fresh-context review
     runner/dispatch.sh     # starts a run when work is open
     prompts/               # PROMPT.md, REVIEW.md, TRIAGE.md
     judges/                # one prompt and schema per failure mode
     routing.json           # item type -> model, effort, budget
     repos/<name>.env       # per repo: verify command, allowlist, caps
     bench/tasks/<id>/      # item text, base commit, held-out check
     bench/replay.sh
     reports/weekly.sh
     cron/crontab
     DECISIONS.md
   ```

3. **Keep run data out of git.** Put logs, artifacts and transcripts in a data directory outside the repo, one folder per run.

## Phase 1: Fix the inner loop

4. **Write `scripts/verify.sh` in the pilot repo.** Strict lint, type check, import-boundary rules, unit and smoke tests, and the build. Keep it to a few minutes. Confirm it exits 0 on a clean tree and non-zero when you break something on purpose.
5. **Move conventions out of prose.** Go through `CLAUDE.md` and `notes.md`. Each rule a lint rule, type or test can enforce becomes one, and the sentence is deleted. Write each custom rule's message to name the root-cause fix.
6. **Clean up what agents will copy.** When a new rule bans a pattern, add punchlist items to remove the existing cases.
7. **Write a tested driver script for proof.** It starts the app and saves output, a screenshot or a trace to `.loop/artifacts/<item>/`, so agents stop improvising evidence.
8. **Pin behavior in untested code.** Before the loop edits a module without tests, the first item writes tests that capture what it does now.

## Phase 2: Upgrade the runner

9. **Confirm the flags on your installed version.** The report's runner was tested against a stub, not a live binary. Run one item by hand with the full flag set before trusting the loop.
10. **Put the agent call in `agent.sh`.** Pinned `claude-opus-5-5` or `claude-sonnet-5-5`, explicit effort, `--permission-mode acceptEdits`, `--permission-prompts none`, an exact allowlist, `--max-budget-usd`, a wall-clock `timeout` and `--output-format json`.
11. **Adopt the reference loop in `run.sh`.** Read exit code, `is_error`, `permission_denials` and `total_cost_usd`; run the verifier yourself; trip on two iterations with no commit, the dollar cap or the iteration cap; write one stop reason per run.
12. **Add three guards the reference runner leaves out.** Fail the run if the diff touches the verifier or existing tests. Stop with `BLOCKED` when an agent writes a blocker. Fail if changed paths fall outside the item's `Scope:` line.
13. **Read routing from `routing.json`.** Item type sets model, effort and per-item budget. On a failed item, move a Sonnet item to Opus at `medium` instead of raising Sonnet's effort, then raise Opus to `high` and `xhigh`.
14. **Prepare for `--bare`.** Pass `CLAUDE.md` with `--append-system-prompt-file` now, and keep the auth method in one env file. Check Anthropic's support article on `claude -p` billing before any long run.
15. **Harden the container.** Non-root user, a git token scoped to one repo that cannot push to the default branch, branch protection with required checks, and egress limited to package registries and the git host.
16. **Write the punchlist template.** One outcome per item, a verb and target in the title, "done" as commands, named proof, named files, the test to add, and an optional `model:` line.
17. **Run ten iterations while watching.** Read every diff. When the agent goes wrong, add a check first, and change the prompt only when no check can catch it.

## Phase 3: Review and merge

18. **Add a fresh-context review.** A separate `claude -p` call on Opus 5.5 at `high` with read-only tools. It sees the spec, the diff and the artifacts, and returns a verdict through `--json-schema` so the script can branch.
19. **Turn findings into items.** One punchlist item per finding, ahead of new features.
20. **Open one PR per run.** You review artifacts first and the diff second, then merge.
21. **Test the reviewer.** Plant a bug the tests miss and confirm the review flags it.

## Phase 4: Intake and dispatch

22. **Define the inputs.** Issues labelled `agent-ready`, a red default branch, review findings, dependency alerts, and an inbox file for notes from your phone. Applying the label is your approval.
23. **Add a triage step.** Haiku 5.5 or Sonnet 5.5 rewrites each raw input into a proper item, or marks it `needs-human` when it involves a decision.
24. **Fix the order.** Broken default branch, then bugs, then maintenance, then features.
25. **Schedule the dispatcher.** Every 20 minutes under `flock -n`. It starts a run if items are open and nothing is active, and otherwise exits without spending tokens. Poll from cron, so nothing needs to be reachable from outside.
26. **Schedule the slow jobs.** Nightly: property, fuzz, mutation and end-to-end tests, with failures becoming items. Weekly: dependency bumps, promoting `notes.md` entries to checks, deleting dead code.
27. **Add the shared guardrails.** A daily dollar cap on top of the per-run cap, a notification carrying the stop reason on every non-success, and a run window outside the hours you use Claude interactively.

## Phase 5: Run records and cost

28. **Write one row per item to `runs.jsonl`.** Item ID, item type, repo, model, effort, stop reason, `total_cost_usd`, duration, verifier result, review verdict, and whether the spend was implementation or verification.
29. **Keep the evidence.** Result JSON, verifier log, artifacts and the diff for every item, plus the session transcript where you can capture it. Phases 6 to 8 are built from this.
30. **Mark rework.** When an item fixes something a merged item broke, link the two. Rework rate is the share of merged items that needed a follow-up fix.
31. **Generate a weekly report.** Rework rate, verifier duration, mutation score, lint violation count, cost per item, cost per PR, cycle time from label to merge, and the share of spend going to verification. Expect verification to be the largest share; the talk cites about 70%.

Collect a full week before starting Phase 6.

## Phase 6: Scores

32. **List the failure modes you saw.** Take them from Phases 2 to 5, not from a generic list.
33. **Send the deterministic ones to checks.** Edited the verifier, touched files out of scope, saved no artifact: these belong in `run.sh` or `verify.sh`.
34. **Write judges for the rest.** Start with four, each a yes or no with a quoted reason:
    - The item added tests that are redundant or assert nothing.
    - The saved proof does not show the acceptance criteria being met.
    - A comment or note justifies a workaround.
    - The agent made a decision the item should have stated.
35. **Run judges on every item.** Haiku 5.5 or Sonnet 5.5 over the diff and artifacts, with results appended to `scores.jsonl`.
36. **Calibrate against yourself.** Hand-grade 20 items. If a judge disagrees with you on more than a few, rewrite its prompt before acting on its flags.

## Phase 7: Your own benchmark and routing

37. **Pick 9 to 12 past tasks.** Three each of small, medium and hard, from real work. Each needs the item text, a base commit and a held-out check the agent never sees.
38. **Replay across configurations.** Sonnet 5.5 at `low` and `medium`, Opus 5.5 at `medium` and `high`. Record pass or fail and cost for each.
39. **Chart cost against quality by task type.** Lloyd's demo had one model at 93% for $2 and another at 95% for about three times the cost; you are looking for the same kind of gap on your code.
40. **Set `routing.json` from the result.** This is where you test the "medium effort is enough" hypothesis. Use the replay to gate changes to the factory.
41. **Rerun on change.** When a model ships, a flag default moves, or a prompt changes materially.

## Phase 8: Agents improve the factory

42. **Add a weekly improvement agent.** It reads scores, stop reasons, rework links and cost outliers, groups them into patterns, and opens a PR against the factory repo.
43. **Require evidence.** Every PR states the pattern, the count ("failed 9 times across 4 items") and the run IDs.
44. **Enforce the order of fixes.** The agent proposes a lint rule, type, test or narrower API first. It may edit a prompt only when it explains why no check can catch the problem.
45. **Gate the merge.** The benchmark from Phase 7 must show no regression. You merge.

## Phase 9: Scale

46. **Add a second lane only when rework is low.** One `--worktree` per lane, its own punchlist slice and notes file, scripted `git worktree unlock` and `remove`, and serial merges with a verifier rerun after each rebase.
47. **Partition by files.** Items that touch the lockfile, the schema or shared routing stay in one serial lane.
48. **Add a second repo.** A new `repos/<name>.env` plus Phase 1 in that repo. The factory repo does not change.

## What to skip

- **A cloud platform or central governance layer.** Overkill for one person, by Lloyd's own account.
- **Public benchmarks as a routing guide.** They disagree by task shape and do not describe your code.
- **`xhigh` as a default.** Reserve it for items where you measured a gain.
- **More lanes as a fix for slow progress.** Check the rework rate and verifier duration first.

## Assumptions to confirm

- **CLI flags and prices come from your Nov 14 report.** I did not re-check them against Anthropic's docs for this plan.
- **I have not seen `run-punchlist.sh`.** The layout in Phase 0 is a target, not a diff against what exists.
- **Thresholds are starting points.** Ten items per PR, 20 hand grades and 9 to 12 benchmark tasks are my choices, not figures from either source.
