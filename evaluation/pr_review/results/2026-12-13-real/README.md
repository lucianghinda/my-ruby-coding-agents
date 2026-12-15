# PR review eval on the real set, 2026-12-13

Eight real cases (see [the eval README](../../README.md)), two rounds, the
logical correctness check only (`--checks logical_correctness`): history
grades only that check in seven of the eight cases. Two arms: `single` (one
logic run) and `multi` (up to three). Model: `claude-opus-5-5` at medium
effort, through `claude -p` with no tools. `inputs.json` holds the SHA-256 of
the template, guidance and cases. The other four checks were not called, so
they show as `invalid` in `scores.json`.

Cost: 32 calls, **$5.94** (cap $10, `--max-usd 10`; no call was refused):
$1.93 for the 16 first logic runs (`single`) and $4.01 for the 16 extra runs
of `multi`. The estimate for this run was $6.25 to $8.89 if every case had
taken three logic runs.

## Numbers

| Measure | single r1 | single r2 | multi r1 | multi r2 |
| --- | --- | --- | --- | --- |
| Verdict correct (4 scored cases) | 1/4 | 1/4 | 1/4 | 1/4 |
| Expected bugs reported as a blocker | 1/5 | 1/5 | 1/5 | 1/5 |
| Expected bugs reported at their lines, any severity | 3/5 | 4/5 | 4/5 | 5/5 |
| Known should/nit problems found | 2/6 | 1/6 | 2/6 | 3/6 |
| False blocks | none | none | none | none |
| Near misses flagged | 0 | 0 | 0 | 0 |

Logical correctness as a check (a positive is a blocker): 1 true positive, 0
false positives, 3 false negatives in every column. Precision 1.0, recall
0.25. No result was invalid.

**The main result: the check sees the real bugs but grades them `should`.**
In three of the four true positives, the bug that a later commit had to fix
was reported at its line with a correct failure scenario, as `should` or
`nit`. Only a `blocker` changes the verdict, so those three reviews would not
have asked for changes. The fixture set never showed this: its planted bugs
were graded `blocker` every time.

## Per case

`blocker`, `should` and `nit` are the severity the bug was reported with;
`-` means no finding at its lines.

| Case | Expected bug | single r1 | single r2 | multi r1 | multi r2 |
| --- | --- | --- | --- | --- | --- |
| `mrca_pr12_readiness_skill` | SKILL.md:51 | blocker | blocker | blocker | blocker |
| `agent_sessions_amp_project_path` | amp.rb:55 | should | should | should | should |
| `agent_sessions_amp_project_path` | amp.rb:58-62 | - | nit | - | nit |
| `agent_sessions_amp_shape_guards` | amp.rb:87-91 | - | - | should (run 2) | should (run 2) |
| `branchproof_jump_operands` | fallback_syntax.rb:55-58 | should | should | should | should |

Known problems below a blocker:

| Case | Known problem | single r1 | single r2 | multi r1 | multi r2 |
| --- | --- | --- | --- | --- | --- |
| `mrca_pr12_readiness_skill` | SKILL.md:81 | found | - | found | found (run 2, as a blocker) |
| `mrca_pr12_readiness_skill` | CHANGELOG.md:3-5 | - | - | - | - |
| `mrca_pr12_readiness_skill` | description.md:28 | - | - | - | - |
| `agent_sessions_opencode_sqlite` | opencode.rb:113, 139-144 (`updated_at` nil) | - | - | - | - |
| `agent_sessions_opencode_sqlite` | opencode.rb:187-190 (raw path in a SQLite URI) | found | found | found | found |
| `agent_sessions_opencode_sqlite` | opencode.rb:84-92 (`DISTINCT` and BLOB values) | - | - | - | found (run 2) |

Near misses: `agent_sessions_scan_rescue` and
`branchproof_jump_tail_statement` got no finding at all in either round.
`agent_sessions_amp_trailing_separators` got one `nit` in round 1, about a
comment that says "below" for code now above it; nothing at the near-miss
lines.

## Misses

- `updated_at` can be nil in `agent_sessions_opencode_sqlite`: never
  reported. The follow-up fix called it critical. Nothing at that commit
  sorts by `updated_at` yet, so the diff alone does not show the damage.
- The second bug of `agent_sessions_amp_project_path` (a nil path past the
  rescue) was missed in round 1 and a `nit` in round 2.
- The bug of `agent_sessions_amp_shape_guards` was never found by the first
  logic run. Run 1 reported a `nit` about a test both times; run 2 found the
  bug.
- The two `nit` problems of pull request 12 (changelog, description) were
  never reported. The first real run with tools had found them.

## Findings outside the ground truth

Nobody has checked these; each may be real or a false positive. They do not
count in the numbers above.

- `mrca_pr12_readiness_skill`: two more blockers, both saying that no step
  makes HEAD the pull request's head (SKILL.md:9 in round 1 run 2,
  SKILL.md:36 in round 2 run 3), and four `should` findings (a PR URL passed
  as a number, the gem check coming after step 1's commits, review-fix
  commits that step 4 then counts as findings, the fallback reviewer).
- `agent_sessions_opencode_sqlite`: a test that cannot prove what its name
  says (both rounds), a legacy storage layer skipped when the database is
  absent, and rows yielded from inside `db.execute` under external iteration
  (both rounds).
- `branchproof_jump_operands`: an operand whose every branch jumps (run 2,
  both rounds).
- `agent_sessions_amp_shape_guards`: a test assertion that would pass
  without the fix (run 1, both rounds).

## Single pass vs multi pass

Today the next logic run starts when the last one reported a finding at a
new place, whatever its severity. The other rule on the table is to start it
only after a new `blocker`. Replaying that rule on these results:

| Case | Extra runs today (r1 + r2) | Extra runs under "new blocker only" | What that rule would have lost |
| --- | --- | --- | --- |
| `mrca_pr12_readiness_skill` | 2 + 2 | 2 + 2 | nothing: every run reported a new blocker |
| `agent_sessions_amp_shape_guards` | 2 + 2 | 0 | the expected bug, both rounds: only run 2 found it |
| `agent_sessions_opencode_sqlite` | 1 + 2 | 0 | the known `DISTINCT` problem (round 2) and one unchecked finding |
| `branchproof_jump_operands` | 1 + 1 | 0 | one unchecked finding |
| `agent_sessions_amp_project_path` | 1 + 1 | 0 | nothing: run 2 was empty |
| `agent_sessions_amp_trailing_separators` | 1 + 0 | 0 | nothing: run 2 was empty |
| the other two | 0 | 0 | nothing |

"New blocker only" would have made 4 of the 16 extra calls and cost $1.52
of the $4.01, so $3.45 for the whole run instead of $5.94. It would have
lost one of the five expected bugs (at any severity: 4/5 and 5/5 for `multi`
fall back to the `single` numbers, 3/5 and 4/5) and one known problem. The
extra runs added no blocker outside pull request 12, where both rules run
them anyway.

The two questions are tied. While real bugs are graded `should`, a rule that
only follows blockers stops exactly where the extra run helps. Extra runs do
not reread the prompt cache (their brief differs), so each costs as much as
a first run: about $0.14 to $0.39 here.

## Limits

- Eight cases and two rounds: direction, not rates. Five expected bugs in
  four cases.
- Seven cases are single commits with a commit message as the description.
- `mrca_pr12_readiness_skill` is the pull request the reviewer's first real
  run reviewed, so it is a replay, not a blind test. It is also the only
  case whose bug was graded a blocker.
- The check saw the code inlined in the prompt, without tools.
- Whether "a later commit had to fix it" means "should block the merge" is a
  judgement. The fixes for the three `should` cases each describe a raise
  that empties a listing or a `SyntaxError` in rewritten code.
