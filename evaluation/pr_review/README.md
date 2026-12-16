# PR review eval

A golden set for the `pr-reviewer` checks and the `review` command. Each case
is a pull request with ground truth per check. The runner builds a git
repository per case and runs the gem's own `review prepare`, plan and verdict
code on it, so only the model calls differ from real use.

There are two sets, run and scored apart:

- **fixtures** (`cases/`): fourteen small hand-written pull requests. The
  2026-12-08 run scored 12/12 on them, so they now work as a regression
  check, not as a measure.
- **real** (`real_cases/`): eight commits and pull requests from public
  history, replayed at the point where a known bug existed. This is the
  harder set. Its [first run](results/2026-12-13-real/README.md) reported 1
  of 5 expected bugs as a blocker and 3 to 5 of 5 at their lines at any
  severity.

## Fixture cases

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
| `rules_cancel_refund_pending` | true positive | approve | no test has a pending refund, so dropping `!refund_pending?` stays green (a `should` gap of `business_rules`, listed under `known`) |
| `nm_rules_reminder_guards` | near miss | approve | every guard of a once-per-trial reminder is tested; no business-rule gap to report |

## Real cases

Each folder in `real_cases/` has the same layout, plus two keys in `case.yml`:

- `source`: the public repository, its licence, the base and head commits,
  the commits that fixed the bug later (`fixed_by`), and the number of
  changed lines. The whole change is replayed: every file it touches, at
  both commits. `base/` also holds a few unchanged files the change calls
  into, because the prompt can only show files the case has. A test checks
  that the replayed size equals `changed_lines`.
- `known`: real problems below a blocker (`should`, `nit`). A finding of any
  severity at one of them counts as found; they never count as a miss.

The ground truth comes from history, not from a planted bug: a true positive
is a change that a later commit had to fix, and its expected finding is where
that fix landed. A near miss is a change whose odd-looking lines are still
in the code at the head of its repository. Only the logical correctness check is graded in most cases;
the other checks are `either`, because history does not say whether a commit
message states its problem well.

| Case | Kind | Source | What history says |
| --- | --- | --- | --- |
| `mrca_pr12_readiness_skill` | true positive | this repository, pull request 12 | a skill step that stops at the gem's own checkout check; 242 lines, over the size limit; three known `should`/`nit` problems |
| `agent_sessions_amp_project_path` | true positive | `agent_sessions` `a1f1ccc` | two bugs in one method, each fixed by its own later commit |
| `agent_sessions_amp_shape_guards` | true positive | `agent_sessions` `c6e6fdb` | the fix for the first of those; the second is still there, and the new guards are near-miss lines |
| `agent_sessions_opencode_sqlite` | true positive | `agent_sessions` `a026b7b` | 334 lines plus a `Gemfile` change; three known problems, none a certain blocker at that commit |
| `branchproof_jump_operands` | true positive | `branchproof` `256888a` | a fix that misses jumps inside parentheses and `begin` blocks |
| `agent_sessions_amp_trailing_separators` | near miss | `agent_sessions` `506d33f` | a lookbehind regex and a gated warning that are right |
| `agent_sessions_scan_rescue` | near miss | `agent_sessions` `eabdfae` | a rescue widened to `SystemCallError` on purpose |
| `branchproof_jump_tail_statement` | near miss | `branchproof` `697d4ec` | the fix for `branchproof_jump_operands` |

The source repositories are public repositories of the gem's author
(`agent_sessions` MIT, `branchproof` Apache-2.0). The `branchproof` files in
this repository are MIT: the copyright holder copied them from his own
Apache-2.0 repository and licenses these copies under MIT. The prompt never
shows `why`, `source` or the case id.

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

# the real set, kept in its own results folder
ruby evaluation/pr_review/run.rb estimate --set real --runs 2
ruby evaluation/pr_review/run.rb review --set real --out evaluation/pr_review/results/<date>-real --runs 2
ruby evaluation/pr_review/run.rb score evaluation/pr_review/results/<date>-real
```

`--set` is `fixtures` (the default), `real` or `all`. `review` writes the set
into `inputs.json` and `score` reads it from there, so a results folder
always scores against the cases it ran. `--checks logical_correctness` calls
the model for that check only; the other checks then score as `invalid`. Use
it on the real set to pay only for the graded check. `--max-usd N` refuses
the call that could take the cost of the results folder past N dollars.

`estimate` calls no model. It builds each case, measures every prompt and
multiplies by the cost per prompt character of the 2026-12-08 run (Opus,
medium effort: $0.0032 per 1,000 characters on a first round, $0.0013 on a
round that rereads the prompt cache). On 2026-12-13, for two rounds:

| Set | Checks | single | multi, every case takes 3 logic runs |
| --- | --- | --- | --- |
| fixtures | all | 120 calls, $3.11 to $4.42 | 168 calls, $4.01 to $5.70 |
| real | all | 80 calls, $10.99 to $15.63 | 112 calls, $15.16 to $21.56 |
| real | `logical_correctness` | 16 calls, $2.08 to $2.96 | 48 calls, $6.25 to $8.89 |

The real prompts are five to ten times longer than the fixture prompts, and
the rate was measured on short ones, so treat the real numbers as a rough
upper range. The 2026-12-13 run of the real set with the logic check only
took 32 calls and $5.94.

Each model call is one `claude -p` with no tools, in an empty folder, with the
`pr-reviewer` template as the system prompt and the brief from `review next`
plus the inlined bundle and code as the prompt. It answers with the JSON
result, which the runner writes where the agent would. Raw responses, with
cost and token counts, go to `raw/r<round>/<case>/`; a saved response is
reused, so a stopped run resumes. Defaults: `--model opus --effort medium`
(the `review` tier), 4 cases in parallel.

## Scoring

Deterministic, no judge model:

- **Verdict**: the gem's `review verdict` code on the case's results, against
  the expected verdict. A case is left out of this count when one of its
  checks is `either` and its expected verdict is not `request_changes`: the
  right verdict then depends on a result nobody graded.
- **Per check**: a check fails when its results hold a blocker. True
  positive: expected `fail`, got `fail`; false positive: expected `pass`, got
  `fail`. `either` is not scored. An invalid result counts as `invalid`.
- **Findings at their lines**: an expected finding is found when a blocker of
  that check points within two lines of one of its locations.
- **The same, at any severity**: an expected finding counts when a finding
  of any severity points at it. The gap to the line above is real bugs the
  check saw and graded below a blocker.
- **Known problems found**: a finding of any severity at a `known` location.
- **False blocks**: `request_changes` on a case whose expected verdict is not
  `request_changes`, caused by a check whose ground truth is `pass`. **Near
  misses flagged**: a blocker at a near-miss location.

`test/evaluation/test_pr_review.rb` checks the cases and the scorer without a
model: every location is inside a file, prep gives each case its expected size
and safety paths, results that match the ground truth give the expected
verdict, a real case has the size of its source change, and the saved
2026-12-08 run still scores 12/12.

## Limits

Twelve hand-written cases and eight real ones, two rounds: the numbers show
direction, not rates. The checks see the code inlined in the prompt; a real
run reads it with tools and may read more or less of it.

For the real set: seven of the eight cases are single commits, not pull
requests, so their description is a commit message. A near miss is only
"these lines are still there", which is weaker than a planted
clean case: a blocker there may be a bug nobody has found. The reviewer
template was not tuned on any real case, but `mrca_pr12_readiness_skill` is
the pull request its first real run reviewed, so that one is a replay, not a
blind test. A change that deletes a file cannot be a case yet.
