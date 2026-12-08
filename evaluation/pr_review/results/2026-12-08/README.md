# PR review eval, 2026-12-08

Twelve fixture pull requests (see [the eval README](../../README.md)), two
rounds, two arms: `single` (one logical correctness run) and `multi` (up to
three). Model: `claude-opus-5-5` at medium effort, through `claude -p` with no
tools. `inputs.json` holds the SHA-256 of the template, guidance and cases.

Cost: the final run took 133 calls and $3.36 ($2.88 shared, $0.48 for the
extra logic runs of `multi`). With the two earlier passes in `superseded/`,
the eval took 307 calls and **$7.76** in all (cap $10). Round 2 cost less than
round 1 because its prompts hit the prompt cache.

## Final numbers

All calls in this run used the final `pr_reviewer` template.

| Measure | single r1 | single r2 | multi r1 | multi r2 |
| --- | --- | --- | --- | --- |
| Verdict correct | 12/12 | 12/12 | 12/12 | 12/12 |
| Logic bugs found | 3/3 | 3/3 | 3/3 | 3/3 |
| Expected findings at their lines | 7/7 | 7/7 | 7/7 | 7/7 |
| False blocks (clean or near miss) | none | none | none | none |
| Near misses flagged | 0 | 0 | 0 | 0 |

Per check, TP/FP/FN/invalid, with precision (P) and recall (R). A positive
is a check that fails:

| Check | single r1 | single r2 | multi r1 | multi r2 |
| --- | --- | --- | --- | --- |
| problem_statement | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 |
| alignment | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 |
| logical_correctness | 2/0/0/0 P 1.0 R 1.0 | 2/1/0/0 P 0.67 R 1.0 | 2/0/0/0 P 1.0 R 1.0 | 2/1/0/0 P 0.67 R 1.0 |
| expert_guidance | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 |
| safety (change types) | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 |

The one false positive: in round 2 the first logic run flagged NFKC
normalization in the unrelated user model change of `misaligned_scope`. The
verdict was still right (`request_changes`, for the scope).

No result was invalid. 7 of 133 replies wrapped the JSON in a code fence; the
runner strips it. A real run writes the file with the Write tool, and the
`review verdict` code rejects a fenced file (fail closed). In one live check
with tools (`claude -p --agent pr_reviewer`, the two-bug case), the agent
wrote plain JSON that passed validation.

## Single pass vs multi pass

The extra logic runs found no new blocker in either round: the first run found
both bugs of `logic_two_bugs_coupon` every time. They ran on 5 cases in round
1 and 6 in round 2, and reported only `should` findings (a missing route, a
coupon redeemed twice by one order, the dormant-users job emailing the same
users again). So `multi` cost 17% more ($0.48 on $2.88) and changed no
verdict. The case meant to test multi pass needs a harder second bug: Opus at
medium effort found both planted bugs every time.

## What changed on the way

Two earlier passes are kept in `superseded/` (scores and raw responses).

- **v1**: 11/12 verdicts in every column. The safety change type "payments,
  billing or money amounts" fired on code near billing: the reminder job in
  `clean_overdue_reminders` (wrong verdict: `needs_human` instead of
  `approve`), the rounding fix in `misaligned_scope` and the coupon. Safety
  precision 0.25. Fix: the default type is now "what a customer is charged,
  paid or refunded", and the agent counts a type only when the diff makes that
  kind of change. Also, the `design_repeated_address` fixture dropped the
  existing `show` action; alignment and logic rightly flagged it, and the
  fixture now keeps `show`.
- **v2**: 12/12 verdicts, but only the safety calls and one case had been
  rerun, so the table mixed two templates. A live run with tools then showed
  the agent citing `diff.patch` line numbers instead of file lines; the
  template now says to cite the line in the file. This final run reran
  everything with that template.
- Three ground-truth entries are `either` (a failure is right too, so it is
  not scored), because the checks found real problems the fixtures did not
  plan for: the coupon lookup bug is also design checklist rule 4 (two
  modules know one format); rounding a total and applying a coupon do change
  what a customer is charged; and the dormant-users job emails the same users
  on every run, which the Rails risk checklist asks about.

The safety wording was changed after seeing v1 on the same twelve cases, so
the final numbers are tuned to this set and optimistic. A fresh set, or real
reverted pull requests, should confirm them before anyone relies on the
verdict.

## Limits

- Twelve hand-written cases and two rounds: direction, not rates.
- The checks see the code inlined in the prompt; a real run reads it with
  tools and may read more or less of it.
- `either` hides three check results from the precision numbers.
