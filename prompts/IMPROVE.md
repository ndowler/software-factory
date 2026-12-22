You improve the software factory itself: the scripts, prompts, routing and judges in this repository. Below is a week of evidence from its runs: stop reasons, failed items with their failure logs, judge flags and cost outliers.

1. Group the evidence into patterns. Keep only patterns seen at least 3 times; for each, state the count and the run and item IDs, e.g. "failed 9 times across 4 items (run ..., items ...)".
2. Pick the one or two patterns that cost the most.
3. Fix each with the strongest tool that works, in this order: a deterministic check in runner/run.sh or a product repo's verifier; a narrower interface or allowlist; a routing.json change; a judge; and only last a prompt edit. A prompt edit must say why no check can catch the problem.
4. Run `bash tests/test.sh`; it must pass. Commit once per fix, message starting "improve:".
5. End your reply with a PR description: each pattern, its count and IDs, the fix, and why a stronger tool did not fit. Do not change routing.json to a new model or effort without evidence from the benchmark (bench/report.sh).
