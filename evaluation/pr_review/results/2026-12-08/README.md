# PR review eval, 2026-12-08

Twelve fixture pull requests (see [the eval README](../../README.md)), two
rounds, two arms: `single` (one logical correctness run) and `multi` (up to
three). Model: `claude-opus-5-5` at medium effort, through `claude -p` with no
tools. 174 model calls in all, **$4.41** (cap $10).

## Final numbers

After the safety wording change and the fixes listed under "What changed
after the first pass" below.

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
| logical_correctness | 2/0/0/0 P 1.0 R 1.0 | 2/0/0/0 P 1.0 R 1.0 | 2/1/0/0 P 0.67 R 1.0 | 2/0/0/0 P 1.0 R 1.0 |
| expert_guidance | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 |
| safety (change types) | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 | 1/0/0/0 P 1.0 R 1.0 |

No result was invalid: every response parsed and passed the schema.

Cost of the final set: $2.93 for the shared calls (every check but the extra
logic runs), $0.66 for the extra logic runs of `multi`. Round 2 cost less than
round 1 because the prompts hit the prompt cache.

## Single pass vs multi pass

On this set the extra logic runs found nothing the first run missed. In both
rounds the first run found both bugs of `logic_two_bugs_coupon`. In
`design_repeated_address`, round 1, the second run reported a new blocker: the
new `label` action has no route. The fixture has no `config/routes.rb` at all,
so this is a gap in the fixture rather than in the change, but it counts as a
false positive. So `multi` cost 22% more ($0.66 on $2.93) and, in one of two
rounds, raised one extra blocker. That matches the article's warning that later
runs drift toward noise. The case that tests multi pass needs a harder second
bug: Opus at medium effort found both planted bugs every time.

## What changed after the first pass

The first pass (v1, scores in `superseded/scores-v1.json`, raw responses in
`superseded/raw-v1/`) had 11/12 correct verdicts in every column:

- The safety change type "payments, billing or money amounts" fired on code
  near billing: the reminder job in `clean_overdue_reminders` (wrong verdict:
  `needs_human` instead of `approve`), the rounding fix in `misaligned_scope`,
  and the coupon in `logic_two_bugs_coupon`. Safety precision was 0.25 (1/3/0
  TP/FP/FN in every column). Fix: the default type is now "what a customer is
  charged, paid or refunded", and the agent counts a type only when the diff
  makes that kind of change, not when it reads that data or sits near it. All
  24 safety calls were rerun.
- `design_repeated_address` had a fixture bug: the head controller dropped the
  existing `show` action. The alignment and logic checks rightly flagged it.
  The fixture now keeps `show`, and the case was rerun.
- Three ground-truth entries became `either` (a failure is right too, so it is
  not scored) because the checks found real problems the fixtures did not
  plan for: the coupon lookup bug is also design checklist rule 4 (two modules
  know one format); rounding a total and applying a coupon do change what a
  customer is charged; and the dormant-users job emails the same users on
  every run, which the Rails risk checklist asks about.

The safety wording was changed after seeing v1 on the same twelve cases, so
the final numbers are tuned to this set and optimistic. A fresh set, or real
reverted pull requests, should confirm them before anyone relies on the
verdict.

## Limits

- Twelve hand-written cases and two rounds: direction, not rates.
- The checks see the code inlined in the prompt; a real run reads it with
  tools and may read more or less of it.
- `either` hides three check results from the precision numbers.
