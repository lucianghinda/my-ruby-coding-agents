# The coverage contract

The contract is a list, written before the research, of what will be looked at — and it is the only
thing that makes the finished document falsifiable. Without it, "I researched the renewal flow"
cannot be argued with. With it, a colleague reads eight rows and says *you missed the listener*,
which is the whole point.

It is also what stops the failure this skill exists to prevent: a document that is accurate about
everything it mentions and silent about the thing that breaks.

## What a row is

| Field | Rule |
|---|---|
| **ID** | `A1`, `A2`, … Stable for the whole run. The audit and the agent returns refer to it. |
| **Name** | What a person would call it. "Automatic renewal enforcement at invoice time". |
| **Boundary** | Exact paths. A directory, a glob, or a list of files. Nothing vaguer. |
| **Why in scope** | Which of the Phase 0 decisions this row serves. A row that serves none is not in scope. |
| **Key files** | The two or three to open first. |
| **Status** | `queued` → `in progress` → `covered` or `skipped — <reason>`. |

Example of a boundary that works and one that does not:

```
A3  packs/invoicing/app/services/**/*.rb  plus packs/invoicing/spec/services/   ✓
A3  the invoicing service layer                                                             ✗
```

The second one cannot be checked, cannot be handed to an agent, and cannot be shown to have been
covered.

## Four rules that carry the weight

**1. Boundaries do not overlap.** Two agents on the same files produce two accounts of the same
code that differ slightly, and you cannot tell which is wrong. When two rows want the same file,
one owns it and the other says so.

**2. No catch-all row.** "Everything else", "supporting code", "misc" — each of these turns the
contract back into a claim about diligence. If a real area exists, give it a row. If it is out of
scope, put it in the out-of-scope list with a reason.

**3. The out-of-scope list is part of the contract, not an afterthought.** It is the half a reader
uses to judge whether you understood the question. The term counts from Phase 1 hand it to you: the
top-level directories with zero hits for any term. Write them down, with one reason each — "no hits for any
term", "read-only reporting, cannot affect the behaviour in question", "the person asking said the
admin panel is out of scope".

**4. `skipped` is a real, useful outcome — but the reason has to be a reason.** Good: "skipped —
generated file, `db/schema.rb`, no behaviour of its own". "Skipped — the two hits are both in a
fixture (`spec/fixtures/subscriptions.yml:<line>,<line>`)". Bad: "skipped — not relevant", "skipped — low
priority", "skipped — ran out of time" *without saying what that leaves unknown*.

## The rows people forget

Run through this list before you call the contract done. Each of these has broken a change that a
research pass had already declared understood:

- **Specs, factories and fixtures.** They pin the current behaviour, and a factory setting the
  attribute in question is a constraint.
- **Config and wiring.** Listeners subscribed by event name, jobs scheduled from YAML, cron,
  initialisers. Invisible to any index.
- **Migrations and the schema.** Column types, null constraints, defaults, and indexes are
  behaviour.
- **API surface.** Entities and serializers expose fields by convention, so a rename changes a
  response without anyone touching the API code.
- **Permissions and visibility scopes.** Who can see or do this today.
- **Feature flags.** Both branches ship. The branch that is off is still code, and its behaviour
  is part of the map.
- **Background jobs and retries.** Where the behaviour happens later, or twice.
- **Admin and internal tooling.** A second code path onto the same data, usually with different
  validation.
- **Reporting, exports, event streams.** Downstream consumers of the shape you are describing.
- **The repo's own written rules.** `AGENTS.md`, `CLAUDE.md`, `docs/` and the guideline files they name, plus the component's
  `docs/`. Not an area to skim — a source to read and name.

## How big is right

Four to ten rows for a broad question. Two or three for a narrow one.

More than about twelve is a signal, not an achievement: the question is really two or three
questions. Split it, research one, and say in the document which of the others were separated out
and why. A twenty-row contract is either padded with rows that serve no decision, or it is honest
about a scope nobody can cover well in one pass — and either way saying so beats grinding through it.

## Closing it

Phase 4 closes the contract, and it has one hard rule from the audit phase that has to be honoured
here too:

**When the audit finds a missing area, add a row and research it. Never widen a row already marked
`covered`.**

Widening it makes the gap disappear from the record. The row that says "added by the coverage audit
after the first pass missed it" is worth more than the tidy version — it tells the next reader, and
the next maintainer of this skill, where this kind of research actually goes wrong.

The contract is done when every row reads `covered` or `skipped — <reason>`, the out-of-scope list
has a reason per entry, and nothing in the document rests on an area that is neither.
