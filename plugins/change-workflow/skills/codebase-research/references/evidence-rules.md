# What counts as evidence, and how to label it

A research document is only worth reading because someone can check it. Everything here exists to
keep that true. Drop these rules and you still produce a document — it just becomes a confident
essay, and the reader has no way to tell which sentences to trust.

## Primary and secondary sources

**Primary** means the thing itself, in this repository, as it is now:

- Ruby source, at a line.
- A migration, or the committed schema file.
- A config file the application actually loads.
- A spec, when the claim is about what is pinned by tests.

**Secondary** means an account of the code by someone who is not the code:

| Source | What it really tells you |
|---|---|
| A README or guideline file | what someone decided the rule should be, when they wrote it down |
| A ticket or its comments | what someone wanted, and sometimes what was agreed |
| A commit message | what the author intended, on a known date |
| A code comment | the same, and often older than the code beside it |
| A colleague, or whoever asked for the research | what they remember |
| A prior research document | what was true at an older commit |
| A subagent's summary | what an agent concluded from reading — not the reading itself |

Secondary sources are useful and you should use them. Three rules:

1. **Label them.** Never launder a secondary source into a flat assertion.
2. **Verify the load-bearing ones against code.** If a decision hangs on it, open the line.
3. **When a secondary source turns out to be wrong, that is a finding.** Write it down, naming the
   source and what the code says instead. This is how a wrong belief gets fixed rather than
   silently worked around.

A guideline file is the highest-value secondary source, because it states a constraint a change
must not break — and it is only findable by string search. Never summarise one you did not open.

## The four labels

Every statement about code is one of these. Nothing is exempt.

| Label | Means | Written as |
|---|---|---|
| *(a citation)* | someone opened this line and it says this | `` `app/models/subscription.rb:<line>` `` |
| `UNVERIFIED` | plausible, nobody opened it | "the job runs nightly — UNVERIFIED, no schedule file found" |
| `CLAIMED by <source>` | a secondary source says so | "CLAIMED by commit `a91f2c3` (2025-03-11)" |
| `ASSUMPTION` | you decided it in order to keep going | "ASSUMPTION: 'period' means the account's local calendar month, not UTC" |

Two failures to watch for, in both directions:

- **A citation that does not support its sentence.** The line exists, the sentence sounds right,
  and the line says something adjacent. This is the most common defect that survives to the reader,
  because a resolving citation looks checked. It is why Phase 6 reads the resolved lines rather
  than only the exit code.
- **Over-labelling.** Marking `UNVERIFIED` something that is plainly there in a file you already
  had open is not caution, it is a way of not doing the work. Open it.

## The three levels of structural evidence

"What calls this" has three different answers with three different strengths. Never mix them
silently — a reader has to know which one they are looking at.

| Level | How you get it | How much to trust it |
|---|---|---|
| **Method-level** — "`Plans::UpdatePlan#update_subscriptions` calls `PlanChanged.new` at line <line>" | `scripts/call_graph.rb` | Highest. A resolver proved it. |
| **Constant-level** — "3 files name this class, 1 a spec" | `scripts/call_graph.rb` | Good but coarse. A file that names the class may not call the method in question. |
| **String-found** — "`config/subscribers.yml:<line>` subscribes by event name" | ripgrep or `git grep` | Weak about structure, authoritative about prose. |

That last row needs care, because "grep is the weak one" is only half true. Grep is weak evidence
about structure: it finds the class name in a comment, in another namespace, and in a fixture. It
is the **only** evidence for two things:

- **The written rule** — a comment above a call site, or the guideline file it points at.
- **Everything reached without naming the constant** — listeners wired by event name, jobs
  enqueued by string, `send` and `constantize`, single-table-inheritance `type` columns,
  serializers, SQL, factories.

So: never grep to answer "what calls this". Always grep to answer "what does this repo say about
it". Different questions, and the second one is where the constraint usually hides.

## Absence is a result, and it has to be written down

The three sentences below are all true statements a research document can make, and they mean
completely different things. Using the wrong one is a defect.

- "Nothing calls this." — only sayable when the resolver, the constant references, and the string
  sweep all came back empty, and you say all three came back empty.
- "No resolved callers; 14 string matches not yet accounted for." — the honest version most of the
  time.
- "Not looked at." — the honest version when you did not look. Perfectly acceptable in a document
  that says so.

Same for searching. When you looked for something and did not find it, **record what you searched
for**. "No existing service does this (searched `search_declarations` for `renewal`, `billing`,
`auto_`; grep for `BillingPeriod` in `app/services`)" is evidence. "There is no existing service" is
a guess wearing a fact's clothes, and it is the specific guess that causes duplicate code.

## How to write a citation

- **Repo-relative path, then the line:** `app/models/subscription.rb:<line>`. Not
  absolute, not just the filename — the checker can often recover a bare filename, but a reader
  cannot.
- **A range only when the whole range is the point:** `subscription.rb:<start>-<end>` for a method body.
- **The line where the claim lives**, not the top of the class. A citation to line 1 of a
  600-line file is a file mention pretending to be a citation.
- **One claim, one citation.** A sentence carrying three facts needs three, or it needs splitting.
- **Quote the code when the exact wording matters** — a guard clause, a default, a comparison
  operator. Four lines maximum; more than that, cite it and describe it.

## Counts are findings, at both ends

A number is a fact about exposure and it belongs in the document.

- **Small counts are the more common case and the more useful finding.** "One definition, two
  callers, one spec" says the risk is not breadth but coupling: those two callers depend on
  whatever changes, and one spec stands between the change and a regression. Write the numbers.
- **Large counts change what you can honestly claim.** Over about 50, say the number, group by
  top-level directory, enumerate only the buckets relevant to the question, and **say plainly that
  the enumeration is partial and where you stopped.** A list that quietly stopped at 50 reads as
  complete.
- **Zero specs is a finding, not reassurance.** It means nothing pins the current behaviour, which
  is exactly the thing the next person needs to know before changing it.
