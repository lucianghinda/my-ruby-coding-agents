# The research document

## Who it is for

One reader: **a competent developer who has never seen this part of the codebase, and is about to
change it.** They have half an hour. They will not open a second file to understand a sentence in
this one.

Three consequences, and they are the whole style guide:

- **Every statement stands on its own.** Never "as described in the section above", never "matches
  row A3", never "the same as the subscription case". State the condition inside the sentence. If that
  means repeating six words, repeat them.
- **Every term is defined the first time it appears.** Spell out abbreviations — "accounts
  receivable (AR)" before "AR". If you coin a compound word, give its plain meaning immediately:
  "a billing period (one subscription, one calendar month of charges)". The sign this rule was broken is a reader
  asking what something means.
- **Plain words, short sentences.** No "keyed off", no "carve-out", no invented labels. Say what
  reads what and decides what: not "the check is keyed off the flag" but "the check reads the
  subscription's `auto_renew_enabled` attribute".

## Budget

| | Broad | Narrow |
|---|---|---|
| Body — sections 3 to 9 | 2,000 words | 800 words |
| Everything else — frontmatter, how-to-read, coverage table, sources | not counted | not counted |

**Count it.** A document nobody finishes is a document nobody uses, and the failure mode of
research is length, not brevity. If you are over, the fix is almost always cutting a
`How it works today` walk from twelve steps to the five that matter — not deleting citations.

## The shape

Write the frontmatter by hand; fill in every `TODO`.

```markdown
---
topic: "automatic renewal at invoice time"
question: "How is automatic renewal decided and validated when an invoice is issued?"
repository: <repo name>
commit: 0123abcd4567...
branch: master
working_tree: clean
researcher: <name> + <agent>
date: 2026-08-17T13:20:11Z
last_updated: 2026-08-17
status: verified
coverage: "7 of 8 areas covered, 1 skipped"
verification: "41 citations checked (2 broken, fixed); 5 audit passes; 2 codex passes"
tags: [research, codebase, billing-periods, invoicing]
---

# How <subject> works today

**<repo name> @ `<sha12>` (<branch>, clean working tree) · researched <date>**
**This describes the code at that commit. Check it again if master has moved.**
```

If the working tree was dirty, or the branch has commits of its own, the header says so in the same
place — a reader has to know whether they are looking at the mainline or at somebody's branch.

### 1. The question, and what it has to make decidable

The question in one sentence, then the 2–5 decisions from Phase 0 as a list. Then one line, verbatim
in spirit: **this document does not decide these; it gathers what is needed to decide them.**

If the research was done with no change in view, say that instead. A reader needs to know the map
was not aimed at anything, because it changes what they can conclude from a gap in it.

### 2. How to read this document

Four lines, no more. This section is why the rest is trustable and it takes ten seconds to read:

```markdown
- `path/to/file.rb:<line>` — somebody opened that line and it says this.
- UNVERIFIED — plausible, nobody opened it.
- CLAIMED by <source> — a ticket, a commit message, a guideline, or a person said so.
- ASSUMPTION — decided in order to keep going, and it may be wrong.
```

### 3. The answer in brief

Under 200 words, plain words, answering the question as asked. Descriptive, not advisory. Someone
who reads only this section should be able to repeat the answer correctly to a colleague.

**Fails when:** it hedges into a summary of the document's structure ("this document covers the
renewal path, the validation layer and…"). Say the answer, not the table of contents.

### 4. How it works today

The main section. Per area from the contract, a numbered walk from the entry point to the data, one
`path:line` per step. Say what each branch does when a step is a condition. Name the flag, the
permission, or the config value when a step depends on one.

**Fails when:** it narrates the code line by line. A reader can open the file. What they cannot get
from the file is the order things happen in, which branch is the common one, and where the behaviour
crosses from one object to another.

### 5. What a change here has to respect

The section that makes this research and not documentation, and the easiest one to get wrong. It
lists the constraints that already exist — invariants, contracts, written rules, data shapes,
ordering requirements, things other code assumes — each with a citation.

**It is still descriptive.** The test is grammatical: every entry says what *is enforced*, not what
*you should do*.

```markdown
✓ Invoices are only created inside a transaction that also writes the audit row
  (`packs/billing/app/services/renew_subscription.rb:<start>-<end>`). Code that writes an invoice
  outside that transaction leaves an audit gap.
✓ `docs/guidelines/service-objects.md:<line>` requires a service object to take its
  dependencies in the constructor and expose a single `#call`.
✓ The `subscriptions.auto_renew_enabled` column is `NOT NULL` with a default of `false`
  (`db/schema.rb:<line>`), so every existing row already has a value.

✗ The transaction should be extended to cover the audit row.        ← a plan, not research
✗ This would be cleaner as a single service.                        ← an opinion
✗ Be careful with the NOT NULL constraint.                          ← says nothing checkable
```

### 6. What is connected to it

The structural facts, with the three evidence levels visibly apart, in the indented form from
`rubydex-for-research.md`. Then three sentences: what the shape shows, which connection a reader
would not have guessed, and what is currently unprotected by specs.

### 7. How it got this way

Short. When it appeared, the tickets in the history, and the one or two commits whose messages
explain something — each labelled `CLAIMED by commit <sha> (<date>)`, because a commit message is
evidence about intent and not proof about behaviour. Include this section only when the history
actually explains something; "this file has 40 commits" on its own is not history, it is a number.

### 8. Patterns this repo already uses

Two or three real examples, quoted, with paths and the date of the most recent commit that touched
each. This is what stops the next change inventing a style the repo does not use. Where two examples
contradict each other, show both and say they differ.

### 9. Things that surprised me

Observations only. Two things that disagree, each cited. No interpretation, no cause, no fix.

```markdown
- `RenewSubscription` checks the subscription's `auto_renew_enabled` attribute
  (`.../renew_subscription.rb:<line>`) while the API entity checks the account's
  (`app/api/entities/invoice.rb:<line>`). They can disagree for a subscription whose account differs.
```

That is the correct form. "This is a bug and should be fixed by…" is not, and belongs in a ticket.

### 10. Open questions

Each one: the question, why the code cannot settle it, and **what would settle it** — a person to
ask, a query to run, a log to check. An open question with no route to an answer is a shrug.

Separate the two kinds, because they go to different places:

- **Needs a person** — a product decision, an intent nobody wrote down, a promise made to a
  customer.
- **Needs more work** — answerable from the code or the data, just not answered yet, with a rough
  size.

### 11. Coverage

The contract table with final statuses, then the out-of-scope list with a reason per entry, then the
limits in plain words:

```markdown
| ID | Area | Status | Notes |
|---|---|---|---|
| A1 | `packs/billing/app/services/` | covered | |
| A5 | `app/admin/` | skipped | read-only screens, no write path onto this data |

Out of scope: 34 of 42 top-level directories contain none of the terms searched. Named here so the absence is
recorded rather than implied: <list, or the file that lists them>.

Limits: ran the narrow size — the coverage lens only, so unverified claims and leaked opinion
were not independently checked. The enumeration of `Invoice`
references stopped at 50 of 1,240; the buckets outside `packs/billing/` were not read.
```

### 12. Sources

Primary and secondary, split, so a reader can see how much of the document rests on code and how
much on somebody's account of it. For each secondary source, say whether it was checked against the
code — and if a secondary source turned out to be wrong, that line is one of the most useful in the
document.

## If it will be read outside the repo

A `path:line` is useless to somebody who has no checkout — a manager, another team, anyone reading it
pasted into a ticket. When that is the audience, add a link beside each citation.
Build the link from the remote and the pinned commit (`https://<forge>/<owner>/<repo>/blob/<sha>/<path>#L<line>`),
so `app/x.rb:<line>` becomes something clickable at exactly the commit the document describes.

Keep the plain `path:line` as well as the link. The link breaks when the remote moves or the repo is
renamed; the path does not, and a reader with the code open in front of them wants the path.

## Narrow form

Required: 1, 3, 4, 5, 10, 11. Fold 6 into 4 as a short paragraph. Drop 2, 7, 8, 9, 12 and add one
line under the header saying which sections were dropped and why. Dropping them is fine; dropping
them silently makes the document look like it found nothing surprising and had no secondary sources.

## Before you call it done

- Every claim has a citation or one of the four labels. No exceptions.
- Nothing recommends, critiques, or theorises — outside section 9, which only observes.
- No statement needs another section to be understood.
- Every term is defined at first use, every abbreviation spelled out.
- The body is inside budget.
- The header carries the commit, and says if the tree was dirty or the branch was not the mainline.
- The coverage section says what was skipped and what the limits leave unchecked.
- Anything you were told that turned out to be untrue is written down, with a path.
