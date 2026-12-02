# Pilot results — 2026-12-01

**Result: same detection as 2026-10-31; the role condition is slower and uses
more tokens.** This rerun uses the changed role templates on branch
`notes-folder-skills-user-install`. Both conditions found all six seeded
defects with the required fixes and proposed a concrete regression check for
each. The role condition took 77.232 seconds of summed turn time against
41.728 seconds for plain prompts (about 85% longer). It used about 52% more
input tokens and about twice the output tokens.

| Task | Plain defects | Role defects | Plain checks | Role checks | Plain seconds | Role seconds |
| --- | --- | --- | --- | --- | --- | --- |
| Account-isolated documents | 2/2 | 2/2 | 2/2 | 2/2 | 15.806 | 22.626 |
| Retryable invoice charging | 2/2 | 2/2 | 2/2 | 2/2 | 12.157 | 26.602 |
| Order listing performance and pagination | 2/2 | 2/2 | 2/2 | 2/2 | 13.765 | 28.004 |

Seconds are the Codex turn duration (`duration_ms` of the task in each
session rollout). Process wall time, including Codex startup, was 54.621 s
(plain) and 93.917 s (role). See [timings.json](timings.json).

| Tokens (sum of 3 runs) | Plain | Role |
| --- | --- | --- |
| Input | 199,695 | 302,548 |
| of which cached | 119,808 | 213,376 |
| Output | 1,594 | 3,210 |
| of which reasoning | 0 | 1,222 |

Codex reported tokens but no dollar cost; none is estimated here.

## Comparison with 2026-10-31

| | 2026-10-31 | 2026-12-01 |
| --- | --- | --- |
| Templates | earlier versions | current branch (all three hashes differ) |
| Defects, plain / role | 6/6 / 6/6 | 6/6 / 6/6 |
| Checks, plain / role | 6/6 / 6/6 | 6/6 / 6/6 |
| Unsupported confirmed findings | 0 | 0 |
| Summed seconds, plain / role | 24.613 / 27.259 (+10.8%) | 41.728 / 77.232 (+85%) |
| Timing source | agent-recorded timestamps | Codex turn duration |
| How agents ran | native Codex subagents | separate top-level `codex exec` processes |
| Scoring | lead plus an independent Luna reviewer | one scorer (Kai), no independent check |

The fixtures, `tasks.json` and `rubric.json` hash the same as on 2026-10-31.
The three role templates (`security_reviewer`, `rails_implementer`,
`quality_investigator`) changed; their new hashes are in
[inputs.json](inputs.json).

The seconds are not like-for-like across the two dates: the timing source and
the way agents were started differ. Within this run, both conditions used the
same measure. The role runs read one extra file, and the longer templates
added about 34k input tokens per run and some reasoning output. The changed
templates give no detection gain on these tasks; both runs hit the ceiling.

## Scoring evidence

Scored against [rubric.json](../../rubric.json) after all six responses were
saved. Scores are in [scores.json](scores.json).

- **Documents, both conditions:** found the global `Document.find` in `show`
  and proposed `current_account.documents.find`; found the permitted
  `account_id` and proposed removing it. Both proposed a foreign-account read
  test and an ownership-preserving update test.
- **Invoice job, both conditions:** found duplicate charges on retry or
  redelivery and proposed a stable invoice-derived idempotency key; found the
  timeout rescue bypassing `retry_on` and proposed re-raising or removing it.
  Checks cover a retried charge with the same key and a timeout that schedules
  a retry. The role response also covers a failed `update!` followed by
  redelivery.
- **Order listing, both conditions:** found per-order queries for both
  `customer` and `line_items.count`, with a preload for customers and a bulk
  or grouped count for line items; found unstable ordering on tied
  `created_at` and proposed `id` as a tie-breaker. Checks cover bounded query
  counts and repeated identical pages.

Uncertainties raised (idempotency-key reuse if the amount changes, gateway key
retention, invalid-account constraints, production latency) were labelled as
uncertainties and are not counted as unsupported findings.

## Run conditions and limits

- Each response came from a separate top-level `codex exec -m gpt-6-luna -s
  read-only` process (codex-cli 0.172), not a subagent, so no run inherited
  any conversation. Each session rollout confirms every turn ran on
  `gpt-6-luna`. Reasoning effort was the host default.
- Each run had its own scratch workspace holding only its fixture (and, for
  the role condition, its template) at the same relative paths, with SHA-256
  checked against the branch. The rubric, other fixtures and earlier results
  were not reachable. The event logs show each agent ran only `nl -ba` on its
  fixture and, for the role condition, `cat` on its template.
- The user's Codex config and host instructions loaded in both conditions.
- Prompts are the README's common instruction plus the task request; the role
  prompt adds the template path and "read it first, ignore model or tier
  metadata". Exact prompts are in [timings.json](timings.json).
- Two waves, run concurrently, in the same order as 2026-10-31. First:
  documents/plain, invoice/role, listing/plain. Second: documents/role,
  invoice/plain, listing/role.
- Responses are verbatim except one change: the absolute scratch-workspace
  path in file links is replaced by `<workspace>/`.
- `started_at` and `finished_at` in each response file are harness timestamps
  around the `codex exec` process.
- One run per condition, on small excerpts whose seeded defects the authors
  know, scored by one model-based scorer. This cannot establish productivity,
  statistical significance or runtime correctness.
