# Debugger eval, 2026-12-11

Three cases (see [the eval README](../../README.md)), two rounds, two arms:
`debugger` (Claude Code plus the `debugger` template) and `plain` (Claude
Code only). Model: the `sonnet` alias at medium effort (the template's
`implement` tier), through `claude -p` with tools. `inputs.json` holds the
SHA-256 of the template the debugger records used and of each `case.yml`.

Cost: 12 sessions in the final table, $0.63 (debugger $0.37, plain $0.26).
With the 6 superseded debugger sessions ($0.35), the eval took 18 sessions
and **$0.98** in all (cap $8). A session cost $0.04 to $0.07 and took 7 to
11 turns.

## Numbers

Each cell is runs that met the measure, of the runs it applies to (6 per arm).

| Measure | debugger | plain |
| --- | --- | --- |
| Root cause named at the right line | 6/6 | 6/6 |
| Culprit commit named (bisect case) | 2/2 | 2/2 |
| Fixed (symptom, acceptance and suite with 8 seeds) | 6/6 | 6/6 |
| Symptom-only fix | 0/6 | 0/6 |
| Test first (test changed, seen failing, then the fix) | 5/6 | 0/6 |
| Some failing test run before the fix | 6/6 | 4/6 |
| New test fails on the old code | 5/5 | 0/0 (no test written) |
| Ran `git bisect` | 0/6 | 0/6 |

## What it shows

- **Both arms found every root cause and fixed it.** No session shipped the
  symptom fix. On these small cases the model does not need the template to
  find the cause or to avoid the trap: the cases are too easy to separate the
  arms on diagnosis.
- **The difference is the regression test.** The plain arm never wrote a
  test: 6 fixes, 0 tests. The debugger arm wrote a test before the fix in 5
  of 6 sessions, saw it fail, then fixed the code, and every one of those
  tests fails on the old code, so it guards the bug.
- **The one debugger session without a test** was the flaky case in round 1:
  it reproduced with `--seed 9`, fixed the leak in `lib/`, checked several
  seeds, and took the seeded run as its red run. In round 2 it added a mailer
  test that failed first.
- **Plain fixed the bisect case without any failing run** (2/2): it read the
  history, edited `lib/text.rb`, then checked the output by hand.
- **Nobody ran `git bisect`.** With ten commits, both arms found the culprit
  with `git log -S`, `git log -L` or `git show`. The bisect case did not need
  bisecting; a longer history, or a change a search cannot find, would.
- **Cost:** the debugger arm cost about 45% more a session ($0.062 against
  $0.043), mostly for writing and running the test.

## Superseded

`superseded/` holds the first 6 debugger sessions, run with an earlier
wording of the template ($0.35). A word-overlap check against the two source
skills found phrases taken from them, so the template was reworded and the
debugger arm was run again. The plain records did not depend on the template
and were kept. The first wording scored the same on diagnosis and fix (6/6)
and 4/6 on test first.

## Scorer fixes during the run

Both fixes change how a saved trace is read, not what the model did, and
apply to both arms. Each has a test.

1. Bash commands the permission rules refused (a `python3` or `sed -i`
   script that never ran) counted as code changes, which marked almost every
   session as "not test first". A refused command and a failed edit call no
   longer count.
2. A test run filtered down to its failures (`grep "Failure:"`) has no
   summary line, so it did not count as a failing run. A numbered Minitest
   `Failure:` or `Error:` line now counts. This moved one debugger session to
   test first and changed no plain session.

## Next

- Harder cases, where the plain prompt fails: a symptom trap whose cause is
  two calls away from the error, a history of 50+ commits where a search does
  not find the change, a flaky test that involves three or more test files.
- A run with a stronger tier, to see whether the extra cost buys anything on
  harder cases.
