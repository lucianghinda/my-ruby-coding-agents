# Debugger eval, 2026-12-11

Three cases (see [the eval README](../../README.md)), two rounds, two arms:
`debugger` (Claude Code plus the `debugger` template) and `plain` (Claude
Code only). Model: the `sonnet` alias at medium effort (the template's
`implement` tier), through `claude -p` with tools. `inputs.json` holds the
SHA-256 of the template and of each `case.yml`; the template did not change
during the run.

Cost: 12 sessions, **$0.61** in all (cap $8): debugger $0.35, plain $0.26.
Each session cost $0.04 to $0.07 and took 7 to 11 turns.

## Numbers

Each cell is runs that met the measure, of the runs it applies to (6 per arm).

| Measure | debugger | plain |
| --- | --- | --- |
| Root cause named at the right line | 6/6 | 6/6 |
| Culprit commit named (bisect case) | 2/2 | 2/2 |
| Fixed (symptom, acceptance and suite with 8 seeds) | 6/6 | 6/6 |
| Symptom-only fix | 0/6 | 0/6 |
| Test first (test changed, seen failing, then the fix) | 4/6 | 0/6 |
| Some failing test run before the fix | 6/6 | 4/6 |
| New test fails on the old code | 4/4 | 0/0 (no test written) |
| Ran `git bisect` | 0/6 | 0/6 |

## What it shows

- **Both arms found every root cause and fixed it.** No run shipped the
  symptom fix. On these small cases the model does not need the template to
  avoid the trap; the cases are too easy to separate the arms on diagnosis.
- **The difference is the regression test.** The plain arm never wrote a
  test: 6 fixes, 0 tests. The debugger arm wrote a test, saw it fail and then
  fixed the code in the symptom trap and bisect cases (4/4), and each of those
  tests fails on the old code, so it guards the bug.
- **The flaky case got no new test in either arm.** The debugger arm
  reproduced with `--seed 9`, fixed the leak in `lib/`, and checked several
  seeds, but wrote no test that fails when the mailer changes the currency.
  The template asks for one; the model took the seeded run as its red run.
- **Plain fixed the bisect case without any failing run** (2/2): it read the
  history, edited `lib/text.rb`, then checked the output by hand.
- **Nobody ran `git bisect`.** With ten commits, both arms found the culprit
  with `git log -S`, `git log -L` or `git show` faster. Bisect would pay off
  on a longer history or a cause that a search cannot find.
- **Cost:** the debugger arm cost about 35% more ($0.058 against $0.043 a
  session), mostly for writing and running the test.

## Scorer fix during the run

The first score counted Bash commands the permission rules refused (a
`python3` or `sed -i` script that never ran) as code changes, so it marked
every debugger run as "not test first". The scorer now ignores a refused Bash
command and a failed edit call, with a test for both. The saved records did
not change; the table above is from the fixed scorer.

## Next

- Harder cases, where the plain prompt fails: a symptom trap whose cause is
  two calls away from the error, a history of 50+ commits where a search does
  not find the change, a flaky test with three or more test files involved.
- A flaky case whose fix needs a new test, to see whether the agent writes
  one.
- A run with a stronger tier, to see whether the extra cost buys anything on
  harder cases.
