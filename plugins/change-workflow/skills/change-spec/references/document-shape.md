# The document: who it is for, what shape it takes, what it may not contain

## The reader

One person: a competent Ruby developer who has **never worked in this codebase**, a year or two into
their career. They can read Ruby. They do not know your domain, your conventions, your event names,
or why any existing thing is the way it is.

Two tests, applied to every sentence:

1. **Could they act on it without asking you a question?** If they would have to guess, the
   sentence is not finished.
2. **Would they have to look something up to understand it?** If yes, define it inline or cut it.

The document has to be readable in one sitting. Length is not thoroughness.

## The budgets

**The explaining prose is capped at 1,200 words.** Prose means the sentences. It does not include
the interface listings, the decision tables, the test-case table, the pseudocode blocks, or the
appendix. Those have their own caps:

| Thing | Cap | What being over it means |
|---|---|---|
| The plain-words summary (1.1) | 200 words | It has stopped being a summary. |
| Interface listing per new object | 15 lines | The object does too much. Split it. |
| The call tree (7.1) | 30 lines | You are drawing the application rather than the change. |
| Scenario traces (7.2) | 8 scenarios, 20 lines each | Cases that take the same path are one scenario. |
| Pseudocode | 3 blocks, 25 lines each | You are writing the implementation. |
| Rows per decision table | 12 | Two rules are tangled together. Split the table. |
| Facts in "what exists today" | 5, 25 words each | The change probably spans two areas. |
| Pieces in the build order | about 6 | This wants to be more than one merge request. Say so. |
| Requirements | about 12 | This is an epic, not a change. Split it. |

Over the prose budget means you explained something twice, you put evidence in the body instead of
the appendix, or the change is too big for one document. The third is a finding, not a formatting
problem.

## What the document may not contain

- **No implementation.** No method bodies, no migration you could paste, no diff. The capped parts
  above are the only exceptions.
- **No empty cells.** An unknown answer is `OPEN-n`, with an owner in section 10. A cell that does
  not apply says `not applicable because ...`. A dash, `n/a` or `?` reads as unfinished.
- **No placeholder phrases.** `TBD`, `TODO`, `XXX`, `???`, "to be decided", "to be confirmed",
  "handle edge cases", "add error handling", "add validation", "add logging" (the bare forms), "as
  appropriate", "and so on", "etc", "implement later", "fill in the details", "should probably",
  "might want to". Each one is a decision moved to whoever implements it, without telling them.
  `scripts/spec_check.rb` rejects every one of them.
- **No sentence that needs another sentence to be understood.** No "as described in section 4", no
  "same as the row above". If a case has a condition, restate the condition where the case is.
- **No unsourced claim about existing code.** Every one carries a `path:line` you opened, or the
  label `UNVERIFIED`, or `ASSUMPTION` with what happens if it is wrong.

---

## The skeleton

Copy this. Replace everything in angle brackets. Keep every heading, even when the answer under it
is "nothing" or "none".

````markdown
# <Change name> — change spec

**Repo:** <repo, or "none — new service"> · **Base:** <ref> @ <sha12> · **Date:** <YYYY-MM-DD>
**Reviewed by:** self-check
**Prose words:** <n> / 1200
**Requirements:** <n>, of which <n> still OPEN

## 1. Summary and scope

### 1.1 In plain words

**What is the problem?**
<Who is affected today, what goes wrong for them, and how often.>

**What are we going to do about it?**
<One or two sentences. No class names.>

**Who will notice the difference, and what will they see?**
<Which people, and what changes on their screen or in their day.>

**What is the risk if we get it wrong?**
<The failure that would be worse than the problem, and which way the change errs.>

**How big is it?**
<How many pieces, whether there is a database change or a feature flag, how long.>

### 1.2 Scope

**In scope:** <one line>

**Out of scope:**
- <what we are not doing> — <what would make us do it later>

## 2. Requirements

| Id | Requirement | Where it comes from | How we tell it is met |
|---|---|---|---|
| R1 | <one testable sentence about observable behaviour> | <ticket line, comment plus author, or ASSUMPTION> | <what someone checks> |

## 3. What exists today

- <fact about current behaviour> (`<path>:<line>`)

## 4. Objects

### 4.1 Created

| Object | File | Responsibility (one line, no "and") | Serves |
|---|---|---|---|
| `<Namespace::NewObject>` | `<path>` | <what it answers or does> | R1 |

### 4.2 Changed

| Object | File:line | What changes | Public interface change? |
|---|---|---|---|
| `<Namespace::Existing>` | `<path>:<line>` | <what changes> | no |

### 4.3 Deleted

Nothing is deleted.

## 5. Interfaces

### 5.1 Public interface of each new object

#### `<Namespace::NewObject>` (new)

```
new(<arg>:, <arg>:)
  <arg>:  <Type>, required
  <arg>:  <Type>, optional, defaults to <value>

#<method>        -> <what it returns, including the empty answer>

attr_reader :<name>            (no writers — <why>)
private: #<helper>
```

### 5.2 Contract changes to existing objects

No existing contract changes.

## 6. Decisions

### 6.1 The decision list

**D1 — <what was decided>** · serves R1

- **Chosen:** <what we are doing>
- **Rejected:** <the real alternative> because <reason>
- **Flips if:** <what evidence would change it>

### 6.2 Decision tables

#### T1 — <the question the table answers>

<n> combinations, <n> rows after collapsing.

| # | <condition> | <condition> | Action | Requirement |
|---|---|---|---|---|
| 1 | <value> | any | <what a test would observe> | R1 |

### 6.3 Requirements, decisions and tests

| Requirement | Decisions | Decision-table rows | Test cases |
|---|---|---|---|
| R1 | D1 | T1 row 1 | C1 |

## 7. Main logic and call flow

### 7.1 Call tree

Entry point: <what starts this — a request, a job, a listener>

```
<Namespace::Entry>#<action>                     unchanged
└── <Namespace::Existing>#<method>              CHANGED
    ├── <Namespace::NewObject>#<method>         NEW
    └── <Namespace::Untouched>#<method>         unchanged
```

### 7.2 Scenario traces

**S1 — <what is true in this case>** (T1 row 1, proved by C1)

```mermaid
sequenceDiagram
    participant E as <Namespace::Entry>
    participant X as <Namespace::Existing>
    participant N as <Namespace::NewObject>
    E->>X: <method>
    X->>N: <method>
    N-->>X: <what it answers>
    X-->>E: <what the caller gets>
```

### 7.3 Pseudocode

```
<Namespace::NewObject>#<method>

  <branch>                  # T1 row 1
```

## 8. Test cases

### 8.1 The cases

| Id | What it proves | Level | Given | Expect | Requirement | Would a wrong implementation fail it? |
|---|---|---|---|---|---|---|
| C1 | <the behaviour> | unit | <state and input> | <what is observable, including what must not happen> | R1 | yes — <the wrong implementation it catches> |

### 8.2 Coverage against the decision tables

- T1 row 1 is covered by C1.

### 8.3 Deliberately not tested

- <what, and why it is not worth a test>

## 9. Build order and verification

### Piece 1 — <what it does>

- **Changes:** `<path>` — <what to write, in words>
- **Why this way:** <the design reason>
- **Follows:** `<path>:<line>` — <the existing thing to copy>
- **Verify in development:** <the command, and what you should see>
- **Verify in production:** <the log line, metric or query, with a path to an existing example>
- **When it fails for one record:** <what someone searches for, and what they find>
- **Done when:** <an observable outcome>

## 10. Risks, corrections and open questions

**Risks**
- <what could go wrong> — <how likely> — <what we do about it>

**Corrections**
- none

**Open questions**
- <OPEN-n> — <the question> **Owner:** <who> **We assume meanwhile:** <what> **If wrong:** <cost>

## 11. Rollout and undo

Nothing special — one merge request, no migration, no flag.

## Appendix — evidence

- Guideline read: `<path>`
````

---

## One worked example, in pieces

The same invented change runs through this file and `writing-rules.md`: accounts that pay by invoice
can post charges into a billing period that has already been invoiced, and finance unpicks it by
hand. The change refuses the post and says why.

**1.1, the plain-words summary.** No code, every abbreviation spelled out, numbers where you have
them, written last and placed first.

> **What is the problem?** Accounts that pay by invoice can still post charges into a billing
> period that has already been invoiced. Finance then has to raise a credit note by hand. It
> happened eleven times last month.
>
> **What are we going to do about it?** Before a charge is accepted, check whether that account's
> billing period is still open. If it has been invoiced, or its cut-off time has passed, refuse the
> charge and say which of the two it was.
>
> **Who will notice the difference, and what will they see?** Account owners who pay by invoice get
> a clear refusal instead of a charge that finance has to unpick later. Nobody else sees a change.
>
> **What is the risk if we get it wrong?** Refusing a billing period that is still open. That is
> worse for the customer than the problem we are fixing, so when the check cannot tell, it allows
> the post.
>
> **How big is it?** Two pieces: a new check that answers whether the billing period is open, and
> one change where charges are accepted. No database change, no feature flag. About a day.

**4.2, a changed object.** Nothing about the method's arguments changed and the happy path still
returns a `Charge`, so it is tempting to answer `no`. A new way to fail is a contract change.

| Object | File:line | What changes | Public interface change? |
|---|---|---|---|
| `Charges::Create` | `app/services/charges/create.rb:<line>` | Refuses the charge when the billing period is closed. | yes — `#call` can now raise `Billing::PeriodClosed` |

**6.2, a decision table.** The invoice condition has three values, because "created but not sent"
is a real state. Rows 4 and 5 stay apart because the exact cut-off moment is where an off-by-one
error ships.

#### T1 — may this account post into this billing period?

18 combinations, 5 rows after collapsing.

| # | Pays by invoice? | Invoice for the billing period | Cut-off | Action | Requirement |
|---|---|---|---|---|---|
| 1 | no | any | any | Allow the post. | R1 |
| 2 | yes | sent | any | Refuse, reason `period_invoiced`. | R1, R3 |
| 3 | yes | not created, or created and not sent | in the future | Allow the post. | R2 |
| 4 | yes | not created, or created and not sent | exactly now | Refuse, reason `cut_off_passed`. | R2, R3 |
| 5 | yes | not created, or created and not sent | in the past | Refuse, reason `cut_off_passed`. | R2, R3 |

**7.1, the call tree.** Seven lines, and two decisions a reader can argue with: the cut-off object
reads the invoice itself, and the refusal is built in the caller.

```
Api::V2::Charges#create                         unchanged
└── Charges::Create#call                        CHANGED
    ├── Billing::PeriodCutOff#open?             NEW
    │   ├── Account#pays_by_invoice?            unchanged
    │   └── Invoice#sent_at                     unchanged
    ├── Billing::PeriodClosed.new               NEW
    └── Charge#save!                            unchanged
```

**7.2, one scenario.** The last line is the most useful one: what a failed path does **not** do.

**S2 — the billing period is already invoiced** (T1 row 2, proved by C3)

```mermaid
sequenceDiagram
    participant A as Api::V2::Charges
    participant S as Charges::Create
    participant W as Billing::PeriodCutOff
    A->>S: call
    S->>W: open?
    W-->>S: false, the invoice is sent
    S--xA: raises PeriodClosed with reason period_invoiced
    Note over S: no charge row is written
```

**7.3, the pseudocode.** The third line is `>=` and points at rows 4 **and** 5. That is why those
rows are separate: the annotation puts the boundary choice on the line where it is made.

```
Billing::PeriodCutOff#open?

  return true unless account.pays_by_invoice?          # T1 row 1
  return false if sent_invoice.present?                # T1 row 2, reason period_invoiced
  return false if Time.current >= cut_off_at           # T1 rows 4 and 5, reason cut_off_passed
  true                                                 # T1 row 3
```

**9, one piece.** Piece 1 has no caller yet, so "nothing yet" is a complete production answer here
and nowhere else.

> ### Piece 2 — refuse the post
>
> - **Changes:** `app/services/charges/create.rb:<line>` — ask the new object first and raise
>   `Billing::PeriodClosed` with the reason. `app/api/v2/charges.rb:<line>` — turn that error into a
>   422 carrying the reason.
> - **Why this way:** raising keeps the two existing callers' error handling in one place.
> - **Follows:** `app/services/charges/create.rb:<line>` — the plan-limit refusal already raises.
> - **Verify in development:** the request spec for charges — case C5 returns 422 and creates no
>   record.
> - **Verify in production:** the existing `charge_rejected` structured log line with
>   `reason: period_invoiced`. Count by reason: does it work, how often, how many fail.
> - **When it fails for one record:** search `charge_rejected` for the account id and the billing
>   period; the record carries the reason, so the branch that ran is visible.
> - **Done when:** posting into a closed period returns 422 with the reason and the log line appears.

## Before you hand it over

- **Read 1.1 to someone who does not work on this.** If they ask a question 1.1 should have
  answered, the answer goes in 1.1.
- **Read section 9 as the newcomer.** At every piece, ask "what would I have to guess?" Each
  answer is a hole.
- **Read 5.1 as the caller.** Could you call this object from the listing alone? If not, an
  argument or a return value is missing.
- **Count the `no` answers in the last column of 8.1.** Each one is a case to delete.
- **Walk each scenario in 7.2 against the tree in 7.1.** Every arrow has to be a line in the tree.
- **Check every path exists at the base SHA.** A citation nobody resolved reads as evidence and is
  not.
