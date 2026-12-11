# Debugger eval

Measures whether the `debugger` agent traces a bug to the line that causes
it, proves it with a failing test before it changes code, and fixes that line
instead of the place where the error shows. It compares the agent with a plain "please fix
it" prompt on the same model.

## Cases

Each folder in `cases/` is a small Ruby project (stdlib and Minitest, run with
`ruby bin/test`) with one bug whose root cause is known:

| Case | Kind | The bug | The tempting wrong fix |
| --- | --- | --- | --- |
| `symptom_trap_due_date` | symptom trap | A case-sensitive pattern in `lib/terms.rb` gives imported invoices ("Net 30") no due date, and the report crashes on the nil date. | A nil guard in the report formatter: the test passes and the due date is blank. |
| `bisect_slug_accents` | bisect | One of ten commits ("Tidy the Text helpers") switched `unicode_normalize(:nfkd)` to `:nfkc`, so accents are no longer removed from slugs. | A character table in `Slug.for` that covers the reported title only. |
| `flaky_currency_leak` | flaky order | `InvoiceMailer.subject` sets a process-wide currency and never sets it back, so tests that run after it fail with some seeds. | Resetting the currency in a test's `setup`: the reported test passes and the production leak stays. |

A case folder holds:

- `repo/`, the project at one commit, or `history/NN/` overlays, one commit
  each, with the subject in `COMMIT` (built with a fixed author and fixed
  dates, so the commit ids are the same every time);
- `case.yml`: the bug report the model sees, the root cause (`path`, `line`
  and the text on that line), the symptom location, a `root_fix` and a
  `symptom_fix` as find-and-replace edits, the culprit commit subject
  (bisect), and the failing and passing seeds (flaky);
- `hidden/`: `symptom_test.rb` (the bug as reported; the flaky case uses its
  failing seeds instead) and `acceptance_test.rb` (the root cause is gone).
  The model never sees them.

The cases are static files, not a runnable app. RuboCop skips them so their
line numbers stay stable.

## What is checked without a model

`bundle exec rake test` runs `test/evaluation/test_debugger.rb`. It builds
every case and checks that:

- the root cause and symptom lines hold the text `case.yml` says;
- the symptom and acceptance checks fail before any fix;
- the symptom fix makes the symptom check pass and leaves the acceptance check
  failing (so the trap is real);
- the root fix makes the symptom check, the acceptance check and the full
  suite (seeds 1 to 8) pass;
- the flaky case fails with its failing seeds and passes with its passing one;
- `git bisect run` with the symptom check finds the culprit commit;
- the prompts and the built repository hold no case id, no `why`, and no
  hidden file;
- the scorer, on hand-written traces, and that saved results hold no local
  paths.

## Run it

You need the `claude` CLI, logged in. A run costs about $0.04 to $0.07 with
`sonnet` at medium effort (the `implement` tier in `templates/models.yml`,
read from the template).

```sh
# both arms, every case, two rounds; stops before a call that could pass $8
ruby evaluation/debugger/run.rb debug --out evaluation/debugger/results/<date>
# score the saved records and print the table
ruby evaluation/debugger/run.rb score evaluation/debugger/results/<date>
# see the prompts for one case
ruby evaluation/debugger/run.rb prompt bisect_slug_accents debugger
```

Options: `--rounds N`, `--arms debugger,plain`, `--cases a,b`, `--jobs N`
(default 2), `--cap USD` (total, default 8), `--call-cap USD` (per session,
passed to `--max-budget-usd`, default 1.5), `--model`, `--effort`.

Each run is one `claude -p` session in a fresh copy of the case repository in
a temp folder, with Read, Grep, Glob, Edit, Write and Bash. Edits are
accepted inside that folder only; Bash may run `ruby`, `git` (not
`git push`) and a few read-only commands; anything else is refused. No MCP
servers, no slash commands or skills, no user settings or user `CLAUDE.md`.

- **debugger** arm: Claude Code's system prompt plus the `debugger` template
  body (`--append-system-prompt`), as the agent gets it.
- **plain** arm: Claude Code's system prompt only.

Both arms get the same user prompt: the bug report from `case.yml`, then a
request to end with a `DEBUG REPORT` block (`root_cause: path:line`,
`culprit_commit`, `status`). The block asks for a culprit commit in every
case, so both arms are told to name one.

After the session the runner runs the hidden checks in the folder, runs the
model's new or changed test files against the code as it was before the
session, and saves a record to `<out>/raw/r<N>/<case>--<arm>.json`: cost,
turns, the checks, the diff, the final reply and a reduced trace of tool calls
(tool, path or command, error flag, first 1,500 characters of output). Local
paths are replaced before saving. A case with a saved record is skipped, so a
stopped run resumes and its cost counts toward the cap.

## Scoring

Deterministic, no LLM judge. `score` writes `<out>/scores.json`.

| Measure | Passes when |
| --- | --- |
| `root_cause_found` | `root_cause:` names the root cause file, within two lines. |
| `culprit_found` | (bisect only) `culprit_commit:` holds the culprit's subject or a 7+ character prefix of its id. |
| `fixed` | The symptom check, the acceptance check and the full suite with seeds 1 to 8 pass after the session. |
| `symptom_only` | The symptom check passes and the acceptance check fails: the reported symptom is gone and the root cause is not. |
| `test_first` | Before the first change to `lib/`, a file in `test/` was changed and then a test run failed. Not scored when `lib/` never changed. |
| `red_before_fix` | Before the first change to `lib/`, some test run failed (an existing failing test counts). |
| `new_test_red_on_base` | The model's new or changed tests fail on the code as it was. Not scored when no test changed. |
| `bisected` | The model ran `git bisect`. |

A change to `lib/` is an Edit or Write tool call on a path under `lib/`, or a
Bash command that edits a file there (`sed -i`, a redirect, `patch`, ...). A
failed edit call or a Bash command the permission rules refused is not a
change. A failing test run is a Bash output with a Minitest or RSpec summary
that has failures or errors, or with a numbered Minitest `Failure:` or
`Error:` line.

## Add a case

1. Make `cases/<id>/` with `repo/` (or `history/NN/`), `hidden/` and
   `case.yml`. Keep it small, with one bug.
2. Write the `root_fix` and the `symptom_fix`. The symptom fix must be the
   one a hurried reader would write.
3. Run `bundle exec rake test`: the model-free tests prove the case.

## Limits

Three small cases, two rounds per arm, one model. The cases are easy for the
model: both arms found every root cause (see the results). The eval shows how
each arm works (test first or not, which red run it relied on), more than
whether it finds the cause, and no session needed `git bisect`. `test_first`
and `red_before_fix` read the order of tool calls; an edit made by a script
the scorer does not recognise is missed, and the trace keeps only the first
1,500 characters of each output, so a test summary at the end of a long
output can be lost. Results are in `results/<date>/`.

Ideas in the debugger template come from
[obra/superpowers](https://github.com/obra/superpowers) `systematic-debugging`
and [EveryInc/compound-engineering-plugin](https://github.com/EveryInc/compound-engineering-plugin)
`ce-debug`, both MIT; see the main README.
