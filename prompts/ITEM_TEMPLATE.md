# Queue item template

The queue lives in `$FACTORY_DATA/queue/<repo>.md`. Intake writes items in this format; you can also add them by hand.
The runner takes the open item (`- [ ]`) with the best type rank (red, bug, finding, maintenance, feature), then file order.

```markdown
- [ ] Add rate limiting to POST /login
  - id: a1b2c3d4                (optional; intake assigns one, otherwise a hash of the title)
  - type: bug                   (red | bug | finding | maintenance | feature; sets model, effort and budget)
  - Scope: src/routes/auth.ts, src/middleware/, tests/auth/rate-limit.test.ts. Do not touch src/db/.
  - Context: use express-rate-limit; copy src/middleware/throttle.ts.
  - Done when: tests/auth/rate-limit.test.ts covers the 6th attempt and passes; scripts/verify.sh exits 0.
  - Proof: verifier output and the 429 response in .loop/artifacts/<id>/.
  - Test: add tests/auth/rate-limit.test.ts.
  - model: opus                 (optional; fable only here, by you: it bills usage credits without a prompt)
  - fixes: 9f8e7d6c             (optional; the merged item this repairs; feeds the rework rate)
```

Rules:
- One outcome per item. If the title needs "and", split it.
- Scope lists every path the item may change, including its test. A change outside it fails the run.
- "Done when" is commands, never "works correctly".
- Leave decisions out. Make the call first, or write the item as "propose options in notes.md".
- States: `- [x]` done, `- [!]` blocked or failed (the runner adds a `result:` line saying why). To retry, fix the item and change `[!]` back to `[ ]`.
