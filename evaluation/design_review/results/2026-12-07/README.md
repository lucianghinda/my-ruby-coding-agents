# Design review results — 2026-12-07

**Result: the new checklist finds the same planted flags and flags about half
as much that is not a problem.** Precision on rules 1-11 went from 0.50 to
0.71 (15 to 6 false positives) with the same recall (15 of 16). Rule 12 is
new: the old checklist saw both naming problems but filed them as `rule -`,
so they count as misses.

Arms: `old` is `docs/design-checklist.md` at `origin/main` (8b5b20a), `new`
is the working tree on branch `design-checklist-aposd`. Both used the same
`coherence_reviewer` template from the branch. One run per arm, 27 cases.

| Rule | new TP/FP/miss | new P | new R | new loc R | old TP/FP/miss | old P | old R | old loc R |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2/0/0 | 1.0 | 1.0 | 1.0 | 2/0/0 | 1.0 | 1.0 | 1.0 |
| 2 | 1/2/0 | 0.33 | 1.0 | 1.0 | 1/7/0 | 0.13 | 1.0 | 1.0 |
| 3 | 0/1/1 | 0.0 | 0.0 | 1.0 | 0/0/1 | - | 0.0 | 1.0 |
| 4 | 2/1/0 | 0.67 | 1.0 | 1.0 | 2/3/0 | 0.4 | 1.0 | 1.0 |
| 5 | 2/0/0 | 1.0 | 1.0 | 1.0 | 2/0/0 | 1.0 | 1.0 | 1.0 |
| 6 | 2/0/0 | 1.0 | 1.0 | 1.0 | 2/0/0 | 1.0 | 1.0 | 1.0 |
| 7 | 1/0/0 | 1.0 | 1.0 | 1.0 | 1/0/0 | 1.0 | 1.0 | 1.0 |
| 8 | 2/0/0 | 1.0 | 1.0 | 1.0 | 2/1/0 | 0.67 | 1.0 | 1.0 |
| 9 | 1/2/0 | 0.33 | 1.0 | 1.0 | 1/3/0 | 0.25 | 1.0 | 1.0 |
| 10 | 1/0/0 | 1.0 | 1.0 | 1.0 | 1/1/0 | 0.5 | 1.0 | 1.0 |
| 11 | 1/0/0 | 1.0 | 1.0 | 1.0 | 1/0/0 | 1.0 | 1.0 | 1.0 |
| 12 | 2/1/0 | 0.67 | 1.0 | 1.0 | 0/0/2 | - | 0.0 | 1.0 |
| 1-11 | 15/6/1 | 0.71 | 0.94 | 1.0 | 15/15/1 | 0.5 | 0.94 | 1.0 |
| all | 17/7/1 | 0.71 | 0.94 | 1.0 | 15/15/3 | 0.5 | 0.83 | 1.0 |

TP/FP count findings, so one case can add more than one FP. P is precision,
R recall, loc R location recall (see the [eval README](../../README.md#scoring)).
Per-case detail is in [scores.json](scores.json).

| By case | new | old |
| --- | --- | --- |
| Near misses flagged (of 6) | 2 | 4 |
| Clean cases flagged (of 3) | 1 | 2 |
| Relabelled findings (at a planted flag, another rule) | 12 | 19 |
| Findings outside the checklist (`rule -`, not scored) | 69 | 74 |

## What the numbers say

- **Recall is at the ceiling.** Both arms pointed at every planted flag
  (location recall 1.0). The cases are small and the flags are plain, so
  this set measures labelling and noise more than finding things.
- **Most of the drop in noise is rule 2.** The old reviewer used rule 2
  ("a constraint that lives only in someone's head") for any unstated
  assumption: 7 false positives, against 2 with the new checklist. Rule 4
  went from 3 to 1.
- **Near misses:** the old arm flagged the near-miss code in four of six
  cases (the error the caller needs, the one-line repeat, the long method,
  the webhook steps); the new arm in two (the long method and the one-line
  repeat). No near miss was flagged for the reason the case tests (same
  signature, length, a needed option): every near-miss hit was a different
  claim about the same lines, mostly rule 2. So the gain does not come from
  the "Don't flag" lines doing their job on the tested patterns; it comes from
  less catch-all use of rules 2 and 4.
- **Rule 3 is never named.** On the hidden rate age, the new arm reported
  it as a correctness finding (`rule -`) and the old arm as rule 7. Both saw
  it; neither called it a false abstraction. Either the case fits rule 7 as
  well, or rule 3's red flag ("a simple-looking API that callers misuse") is
  too vague to apply. Worth a second rule 3 case before changing the rule.
- **Rule 12 works as intended.** The old arm reported the 5000-second
  timeout and the two meanings of `status` as `rule -`; the new arm named
  rule 12 both times, with one extra rule 12 finding on the dispatcher case
  (SMS length unit).
- Remaining new-arm noise: rule 9 on error handling the change did not add
  (an import that stops at the first bad row, Redis errors in the rate
  limiter), rule 2 on two near misses and the clean plan, rule 3 and rule 12
  on the dispatcher, rule 4 on the long method.

## Changes during the run

Logged here because they change what was measured.

1. **Two near-miss cases had real defects that were not planted.** Both arms found
   them, so the ground truth was wrong, not the reviewer:
   - `nm4_steps_own_decisions`: `Billing::Event.parse` raised `KeyError` for
     events that are not about a subscription, although the code said such
     events are ignored, and `ApplyEvent` raised on an unknown subscription.
     Fixed both; ranges updated.
   - `nm8_long_deep_method`: the weight-band fallback silently priced
     overweight parcels at the top band, and the code assumed sorted bands.
     Added a comment that states both.

   Both cases were rerun in both arms (4 calls). The first responses are in
   [superseded/](superseded/) and are not scored.
2. **The scorer was changed once, before the final scoring, to treat both
   arms the same.** The first version ignored a different-rule finding at a
   planted location only when another finding had already found the flag,
   and counted it as a false positive otherwise. That favoured the arm that
   found the flag: the same kind of finding next to the planted lines was
   forgiven in one arm and counted in the other. Now such a finding is
   "relabelled" in both arms: not found, not noise. With the first scorer
   (before the case fixes) the totals were new 17/13/1 and old 15/22/3.

3. **Whole-file findings no longer count as a location hit.** Most
   responses end with a `rule -` line over the whole file ("no tests"), which
   overlaps every expected range in it. Location recall now ignores such
   lines (a strict hit still counts). Every location hit and every strict hit
   in this run was also read by hand: each one names the planted flag. The
   numbers did not change.

No case was changed to make an arm win. The other false positives were
read by hand; most are plausible review comments that a stricter reader
would call noise for this change.

## Run conditions

- Model `claude-opus-5-5` (Claude Code alias `opus`) at medium effort, the
  `review` tier in `templates/models.yml`. Every saved response reports that
  model. Claude Code 2.1.329.
- Each call: `claude -p --tools "" --strict-mcp-config
  --disable-slash-commands --no-session-persistence --setting-sources project
  --output-format json`, in an empty temp folder. With `--setting-sources
  project` and no project, no user settings, plugins or hooks load.
- 58 calls in this folder (27 per arm, plus the 4 reruns), about $3.76 by
  Claude Code's own cost report, about 1,300 seconds of summed call time with
  five calls in parallel. Before the run, one smoke call on one case (Opus)
  and two short calls (Haiku) checked the flags; they are not saved.
- After the run, one sentence in the checklist's "Fixes" intro was
  reworded ("Where the book says the rule can be taken too far" became
  "Where a rule can be taken too far"), so the committed file's SHA-256
  differs from `arms.new.checklist_sha256` in [inputs.json](inputs.json).
  No rule, fix or "Don't flag" line changed.
- Raw responses are verbatim. They contain no paths from the machine they
  ran on.

## Limits

One run per arm, on 27 small cases written by the person who changed the
checklist, scored by rule and line overlap. A difference of one or two
findings per rule is within run-to-run variation, which this run did not
measure. The precision gain is the clearest signal; the per-rule numbers
are too small (one or two cases per rule) to rank rules. A stronger test:
cases from reverted PRs and confirmed review findings, several runs per arm,
and a second model family.
