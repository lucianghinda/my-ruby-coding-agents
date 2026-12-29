# Design review eval

Measures how well a reviewer finds design problems with the
[design checklist](../../docs/design-checklist.md), per rule: how many
planted red flags it finds (recall) and how much it flags that is not a
problem (precision). A reviewer that reports every red flag it can imagine
is as useless as one that finds nothing; a noisy reviewer blocks every
change. So the set has three kinds of cases:

- **True positive** (`r<rule>_*`): small code with one planted red flag. The
  reviewer should report it, with the right rule, at the right lines.
- **Near miss** (`nm<rule>_*`): code that looks like a red flag but falls
  under the rule's "Don't flag" line (a dispatcher with the same signature, a
  long but deep method, a one-line repeat, an option callers need, an error
  the caller needs). The reviewer should not flag it.
- **Clean** (`clean_*`): nothing to report.

The cases are static Ruby and Markdown files, not a runnable app. RuboCop
skips them so their line numbers stay stable. Do not copy them into an
application.

## Run it

You need the `claude` CLI, logged in. Each call costs about $0.06 with
`opus` at medium effort (the `review` tier in `templates/models.yml`); a full
arm is 29 calls.

```sh
# new checklist (working tree)
ruby evaluation/design_review/run.rb review --arm new --out evaluation/design_review/results/<date>
# old checklist, read from a git ref
ruby evaluation/design_review/run.rb review --arm old --ref origin/main --out evaluation/design_review/results/<date>
# score every saved response and print the table
ruby evaluation/design_review/run.rb score evaluation/design_review/results/<date>
# see the exact prompts for one case, without calling a model
ruby evaluation/design_review/run.rb prompt r6_pass_through_methods
```

Options: `--cases a,b` runs a subset, `--jobs N` sets how many calls run at
once (default 4), `--model` and `--effort` change the model.

Each call is `claude -p` with no tools, no MCP servers, no skills and no user
settings, run in an empty temp folder. The system prompt is the
`coherence-reviewer` template plus the checklist; the user prompt is the
change description and the case files with line numbers, then a request to
end with a `FINDINGS` block, one line per finding:
`rule <#> | path:first-last | red flag`. The reviewer never sees the case id,
the expected findings or the reason. Raw responses are saved to
`<out>/raw/<case>--<arm>.json`, and a case with a saved response is skipped,
so a stopped run resumes. `<out>/inputs.json` keeps the SHA-256 of the
template, each arm's checklist and each case.

Both arms use the working tree's `coherence-reviewer` template, so only the
checklist differs.

## Scoring

Deterministic, no LLM judge. A finding is "at" a location when its line range
overlaps it, give or take two lines.

- **True positive:** a finding with an accepted rule at an expected location.
  The first rule in `rules` is the planted one; the others are accepted
  because their fix is the same (a shallow class that is also leakage).
- **Miss:** an expected flag no accepted finding points at.
- **False positive:** a checklist finding (a rule number) at none of the
  expected locations. On a near miss or clean case, every checklist finding is
  one.
- **Relabelled:** a finding at an expected location with another rule. It
  does not count as found and does not count as noise. This keeps both arms
  even: a second, different finding next to the planted flag is not punished
  in one arm and forgiven in the other.
- **Location recall:** an expected flag counts as found when any finding,
  with any rule or `rule -`, points at it. This shows whether the reviewer
  saw the problem even when it named another rule or none. A finding that
  spans the whole file ("no tests") does not count here.
- Findings with `rule -` (correctness, tests, scope) are not scored.

The table reports TP/FP/miss per rule, precision, recall and location recall,
for rules 1-11 (in every checklist) and for all rules. A checklist from before
rule 12 or 13 has a recall of 0 for that rule by construction; compare rules
1-11 then.

## Add a case

1. Make a folder `cases/<kind prefix><rule>_<short_name>/` with the code at
   the paths a reviewer would see (`app/models/...`). Keep it small and
   otherwise clean: every other red flag in it will count against the
   reviewer.
2. Write `case.yml`:

   ```yaml
   kind: true_positive          # or near_miss, clean
   rule: 6                      # the planted rule (none for clean)
   description: The PR description the reviewer sees. No hints.
   why: One line, for people: why this is (or is not) a red flag.
   expected:                    # true positives only
     - rules: [6, 1]            # planted rule first, then accepted alternatives
       flag: pass-through methods
       locations:
         - app/services/subscription_service.rb:1-17
   not_expected:                # near misses only
     - location: app/notifiers/notifier.rb:1-8
       why: dispatcher with the same signature
   ```

3. Run `bundle exec rake test`: it checks that every location points inside
   a case file, that every rule has a true positive, and that the prompt does
   not leak the ground truth.
4. Run the new case in both arms with `--cases <id>` and read the response.
   When the reviewer flags something real that you did not plant, fix the
   case, not the scorer, and say so in the results README.

The best cases come from real work, not from invented code: a PR that was
reverted or rolled back, a bug traced to a design problem, or a real review
finding that a person confirmed (true positives), and a real review comment
that the author rightly rejected (near misses). Strip names and anything
private, cut the code down to the part that matters, and keep the reason in
`why`.

## Limits

One run per arm on small cases whose authors know the planted flags, scored
by matching rule and lines. The numbers move between runs; treat a
difference of one or two findings as noise. Line overlap can credit a finding
that names the right rule for a different problem at the same lines. The
model sees whole files, not a diff. Results are in `results/<date>/`.
