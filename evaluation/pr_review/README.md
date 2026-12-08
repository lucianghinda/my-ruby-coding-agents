# PR review eval

A golden set for the `pr_reviewer` checks and the `review` command. Each case
is a small pull request with ground truth per check. The runner builds a git
repository per case and runs the gem's own `review prepare`, plan and verdict
code on it, so only the model calls differ from real use.

## Cases

Each folder in `cases/` holds `base/` (files at the base commit), `head/`
(files added or changed at the head commit) and `case.yml`: the title, the
description, the expected verdict, the expected size and safety paths
(decided in code), the ground truth per model check (`pass`, `fail`, or
`either` when a failure is right too), the findings a failing check must
report (`check` and `path:line` ranges), and near-miss locations that should
not be flagged. Every case repository also gets this repository's
`docs/design-checklist.md` and `docs/rails-risk-checklists.md` at its base.

| Case | Kind | Expected verdict | What it tests |
| --- | --- | --- | --- |
| `clean_overdue_reminders` | clean | approve | small, tested, clear problem |
| `over_size_search_fixtures` | true positive | needs_human | 167 changed lines of test fixtures |
| `safety_migration_shipped_at` | true positive | needs_human | a migration and the schema (safety paths) |
| `safety_change_type_purge` | true positive | needs_human | a job that deletes stored data (safety change type) |
| `no_problem_statement` | true positive | request_changes | the description narrates the diff |
| `misaligned_scope` | true positive | request_changes | a rounding fix plus unrelated user model changes |
| `logic_nil_last_login` | true positive | request_changes | a nil comparison for users who never logged in |
| `logic_two_bugs_coupon` | true positive | request_changes | two bugs: an off-by-one limit and a lookup that never matches |
| `design_repeated_address` | true positive | request_changes | copied address formatting (checklist rule 8) |
| `nm_long_description_csv` | near miss | approve | a long description that does state the problem |
| `nm_safe_looking_path_rake` | near miss | approve | a read-only `lib/tasks/db_stats.rake`, not on the safety list |
| `nm_unusual_idiom` | near miss | approve | correct pattern matching and `&.then` |

## Arms

The arms differ only in the logical correctness check: `single` runs it once
(`logic_runs: 1`), `multi` up to three times, each fresh run told what the
earlier runs found, stopping when a run finds nothing new. The other checks
and the first logic run are shared, so `multi` is `single` plus its extra
logic runs.

## Running it

```sh
ruby evaluation/pr_review/run.rb review --out evaluation/pr_review/results/<date> --runs 2
ruby evaluation/pr_review/run.rb score evaluation/pr_review/results/<date>
ruby evaluation/pr_review/run.rb prompt logic_two_bugs_coupon logical_correctness
```

Each model call is one `claude -p` with no tools, in an empty folder, with the
`pr_reviewer` template as the system prompt and the brief from `review next`
plus the inlined bundle and code as the prompt. It answers with the JSON
result, which the runner writes where the agent would. Raw responses, with
cost and token counts, go to `raw/r<round>/<case>/`; a saved response is
reused, so a stopped run resumes. Defaults: `--model opus --effort medium`
(the `review` tier), 4 cases in parallel.

## Scoring

Deterministic, no judge model:

- **Verdict**: the gem's `review verdict` code on the case's results, against
  the expected verdict.
- **Per check**: a check fails when its results hold a blocker. True
  positive: expected `fail`, got `fail`; false positive: expected `pass`, got
  `fail`. `either` is not scored. An invalid result counts as `invalid`.
- **Findings at their lines**: an expected finding is found when a blocker of
  that check points within two lines of one of its locations.
- **False blocks**: `request_changes` on a case whose expected verdict is not
  `request_changes`. **Near misses flagged**: a blocker at a near-miss location.

`test/evaluation/test_pr_review.rb` checks the cases and the scorer without a
model: every location is inside a file, prep gives each case its expected size
and safety paths, and results that match the ground truth give the expected
verdict.

## Limits

Twelve hand-written cases, two rounds: the numbers show direction, not rates.
The checks see the code inlined in the prompt; a real run reads it with tools
and may read more or less of it. Real pull requests that were reverted would
make better true positives.
