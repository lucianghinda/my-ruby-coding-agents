# Auditing the research

Two checks, cheapest first, because the first removes work the second would otherwise waste effort
on. The citation script catches broken references for nothing; there is no point paying a reasoning
pass to notice a line number that does not exist.

1. `scripts/verify_citations.rb` — mechanical, seconds.
2. Two fresh Claude passes — one lens each, in parallel.

Run the script first and fix what it finds, including the section headed "resolves, but the claim's
words are not on that line". Those are citations one or two lines off, and they are the defect the
reasoning passes waste the most effort rediscovering.

## Rules for every reasoning pass

- **Fresh.** An audit agent must not have done the research. An agent that already believes the
  document will confirm it.
- **It reads the document and the repository**, and every finding names a `path:line` it opened.
- **It reports on the document, never on the code.** "This service is doing too much" is not a
  finding here. "The document says this service only writes invoices; it also enqueues
  `Billing::NotifyJob` at `renew_subscription.rb:<line>`" is.
- **Padding is a failure.** Say so in the prompt: a pass that finds two real things on a good
  document has done its job. Five vague concerns is worse than nothing, because you now have to
  check them.
- **Fixed output shape**, so the returns can be merged without re-reading each in full.

Give every pass this ending:

```
Return exactly:

## LENS: <the lens name>
## VERDICT: clean | findings
## FINDINGS
### [P1|P2|P3] <one-line title>
- Where in the document: <quote the sentence, or the section and heading>
- What is wrong: <plainly>
- Evidence: <path:line you opened, and what is on it>
- Confidence: high | medium | low
## WHAT I COULD NOT CHECK
- <plainly>

P1 = a reader relying on this document would get it wrong in a way that matters.
P2 = real, but a careful reader would survive it.
P3 = worth fixing, not worth arguing about.
```

## The two lenses

### 1. Coverage

```
Read this research document and the repository. Your only question: what is missing?

- Name any area of the code that bears on the document's question and does not appear in its
  coverage table. Give the paths. Say how you found it — a caller the document does not mention, a
  config file, a second code path, a job, a spec directory.
- Take the questions the document says it exists to make decidable. For each, name what a reader
  still cannot answer from this document.
- Read the coverage table and the out-of-scope list. Is anything marked `covered` that plainly is
  not? Is anything in the out-of-scope list that actually matters?
- Ask what a stranger to this code would ask on reading it, and which of those questions it cannot
  answer.

Do not report style, length, or wording.
```

**When this lens finds a real gap: add a contract row and research it.** Never widen a row already
marked `covered` — that removes the gap from the record, and the record of where the first pass went
wrong is worth keeping.

### 2. Unverified claims

```
Read this research document and check its evidence, statement by statement.

- Find every statement about the code that carries no `path:line` and no label (UNVERIFIED,
  CLAIMED by <source>, ASSUMPTION). List them.
- For each citation, open the line. Does that line support the sentence citing it? Report every case
  where it resolves to a real line that says something different or something narrower. This is the
  most valuable thing you can find here: a citation that resolves looks checked.
- Find statements presented as fact that are really a secondary source — a commit message, a ticket,
  a comment, a guideline — and are not labelled as one.
- Find labels used where they should not be: something marked UNVERIFIED that is plainly visible in
  a file, or an ASSUMPTION the code settles either way.
- Find any sentence that recommends, judges the code, or explains a cause without a citation. The
  document is not allowed to do that outside "Things that surprised me".

Quote the document sentence in every finding.
```

Narrow size runs lens 1 only. Say in the document's coverage section which lens did not run and
what that leaves unchecked.

## Reconciling

1. **Coverage of the audit first.** Which lenses ran and whether the citation script exited zero.
   Write the outcomes down before the findings, so a thin audit cannot read as a clean one.
2. **Deduplicate** by document section plus underlying issue.
3. **Adjudicate.** Open the code for every finding and decide — say which way and cite what you
   read.
4. **Check every claim about a convention.** A pass can assert a rule this repo does not hold.
   Before accepting "this contradicts the guidelines", find the file that states the rule and cite
   it. Drop the ones you cannot ground.
5. **Apply, then account.** Every accepted finding changes the document. Every rejected one gets one
   line saying why. A finding you silently dropped is a finding you will meet again, from a reviewer,
   at the worst moment.
6. **Set `status: verified`** in the frontmatter only when the citation script exits zero and the
   audit outcomes are recorded. Otherwise leave it `draft` and say why in the coverage section.

## What a good audit looks like

Not a long list. On a document that was researched properly, expect: two or three broken citations
the script caught, one coverage gap that becomes a new contract row, and a handful of P2 wording
fixes.

An audit returning twenty P1 findings means the research phase was skipped, not that the audit
worked well. Go back to Phase 2 rather than patching the document twenty times.
