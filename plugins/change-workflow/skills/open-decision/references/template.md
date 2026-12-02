---
label: <label>
status: open            # open | deciding | decided | dropped
created: YYYY-MM-DD
updated: YYYY-MM-DD
repo: <repo name>
commit: <sha at the last update>   # "dirty tree" when it was
owner: <who decides>
sources: <this session | transcript path | pasted summary>; <research doc path>
---

# <The issue, as a question: "How should we stop X from Y?">

**Status:** open · **Leaning:** none yet · **Next step:** <one step, who does it>

## The problem
<Two to four sentences in plain words: what goes wrong, for whom, how often, how we know.>

How it shows up:
- <symptom> — <source label>

## What we know
- <fact> — `path:line`
- <fact> — CLAIMED by <who>

Related: <research doc, ticket, earlier discussion> — <one line on what it adds>

## What we don't know yet
- <unknown> — matters because <which option it decides between>

## Options
### A. <short name>
- **What:** <one or two sentences>
- **Cost:** <effort, size of change, who else is touched>
- **Risk:** <what could break, how bad, how we would notice>
- **Depends on:** <unknowns or other work>
- **For:** <evidence, with labels> · **Against:** <evidence, with labels>
- **Status:** open | leaning | ruled out YYYY-MM-DD — <reason, source> | chosen

### B. <short name>
<same fields>

### Z. Leave it as it is
<same fields; the cost of doing nothing is a real cost>

## How we will decide
What matters most, in order: <e.g. no data migration, under a week of work, no new dependency>.

## Steps to decide
| # | Step | Settles | Who | Status | Result |
|---|---|---|---|---|---|
| 1 | <measure / ask / spike / research> | <confirms or rules out A or B> | <person or role> | todo | |

## Decision
<Empty until decided. Then: the choice in the owner's words, the date, the evidence that settled
it, and the link to the spec or ADR.>

## Log
- YYYY-MM-DD <who / which session>: <what changed in this file, in one line>
