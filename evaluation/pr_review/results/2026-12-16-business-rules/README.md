# PR review eval, 2026-12-16: the business_rules check

Fourteen fixture pull requests: the twelve of 2026-12-08 plus
`rules_cancel_refund_pending` and `nm_rules_reminder_guards`. One round, both
arms. Model: `claude-opus-5-5` at medium effort, through `claude -p` with no
tools. Every call used the template with the new `business_rules` check.

Cost: 81 calls and $3.08 in this folder. An earlier draft of
`nm_rules_reminder_guards` cost $0.36 more, and its responses were deleted
(see below), so the eval took **$3.44** in all (cap $4.00).

## Numbers

| Measure | single r1 | multi r1 |
| --- | --- | --- |
| Verdict correct | 14/14 | 14/14 |
| Logic bugs found | 3/3 | 3/3 |
| Expected findings at their lines | 6/7 | 6/7 |
| Known should/nit problems found | 1/1 | 1/1 |
| False blocks | none | none |
| Near misses flagged | 0 | 0 |
| Business-rule gaps at near misses | 3 | 3 |

Not measured: the cap held back the last calls, so `safety_change_type_purge`
has no result for four checks and `safety_migration_shipped_at` for all six.
Both still get the right verdict (`needs_human`), but only because a missing
result fails closed, not because the checks ran. The expected finding that was
not found is in one of these two cases.

## What the new check did

- `rules_cancel_refund_pending`: found the gap at `app/models/order.rb:10`,
  named the mutation (`paid? && !shipped?` keeps all three tests green) and
  gave the missing test, plus a second one for a rejected refund. `should`,
  so the verdict stays `approve`.
- `nm_rules_reminder_guards`: no findings in any check.
- The three "gaps at near misses" (`clean_overdue_reminders`,
  `nm_safe_looking_path_rake`, `nm_unusual_idiom`) are `should` findings
  where the diff adds code with no test at all (the job, the rake task, the
  client). They are real gaps; the near-miss lines in those cases were
  written for blockers, so this row counts noise and real gaps alike. None
  changed a verdict.
- In `logic_two_bugs_coupon` the check also reported the off-by-one as a
  `defect` blocker, the same bug `logical_correctness` found. Its truth there
  is `either`.

## The first draft of the near-miss case

Its first draft (a renewal reminder with a read-then-write guard) was flagged
by three checks, and they were right: two runs could both send, and a
reminder flag that is never cleared skips every later renewal. The case was
rewritten as a once-per-trial reminder with a conditional `UPDATE`, and its
responses deleted before the full run.
