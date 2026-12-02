# Writing rules, section by section

Section numbers are the sections of the change-spec document: **1** summary and scope, **2**
requirements, **3** what exists today, **4** objects, **5** interfaces, **6** decisions, **7** main
logic and call flow, **8** test cases, **9** build order and verification, **10** risks and open
questions, **11** rollout and undo.

## Requirements (section 2)

**One sentence about observable behaviour, that someone could write a failing test from, with a
real source.** Three tests for each one: could you write a failing test from this sentence alone;
does it name who or what, in which situation, and what happens; where did it come from. Legal
sources: a ticket line, a comment plus who wrote it and when, a decision-log entry, a person and a
date, or you. No source is not legal.

Getting them out of a request:

1. Read the whole request and every comment. The real contract is often in a comment.
2. Split every "and". Two behaviours are two requirements with two tests.
3. Set aside sentences that describe a mechanism. "Use a service object" is a decision for section 6.
4. Write down what the request does not say. Every rule the change needs but nobody stated is a
   question for the owner or an `ASSUMPTION`. Both are visible; neither is silent.
5. Number them `R1`, `R2`, … and never renumber once the table has been shown to anyone.

| Written as | Why it fails | Write instead |
|---|---|---|
| "Posting should be fast." | Fast is not a number. | "Posting returns within 500 ms at the 95th percentile", read from a named dashboard. Or drop it. |
| "Use a service object for the check." | How, not what. | A decision in section 6, with the option it beat. |
| "Fix the invoice bug." | Restates the goal. | "An account paying by invoice cannot post a charge into a billing period that has been invoiced." |
| "Handle the edge cases." | Names nothing. | List the cases. Each is a requirement or a test case. |
| "Support bulk posting too, if easy." | Two requirements and a maybe. | A requirement, or an out-of-scope line with what would bring it back. |

An invented requirement stays in the table with `ASSUMPTION` as its source and a line in section 10.
A requirement nobody can answer yet gets an `OPEN-n` id in "how we tell it is met" and carries that
id into the decision table and section 10. Do not delete it and do not answer it silently.

**The out-of-scope list:** one line each, what we are not doing and what would make us do it later.
An item with no "what would make us do it later" is a decision in disguise.

## Objects and interfaces (sections 4 and 5)

**An object** is anything with a name something else depends on: a class or module, a table or
column, a migration, a background job and its argument list, an API entity or JSON shape, an event
name and payload, a feature flag, a rake task, a scope, an enum, a constant, a configuration key.

**Public interface in Ruby** is wider than the `private` keyword: the initializer signature, public
methods, `attr_*`, what a method returns including `nil` and `[]`, what it raises, public constants,
scopes and their default order, enum values, columns other code reads, an API entity's field set, a
job's argument list, an event name and payload.

**The interface listing**, one block per new object, fifteen lines at most:

- Write the arguments the way they will be called: keyword with the colon, positional without.
- Say required or optional, and give the default when optional. "Optional" with no default means the
  implementer picks `nil`.
- Say the type. If duck-typed, say what it must respond to.
- Say what each method returns, including the empty answer. `-> String` and `-> String, or nil` are
  different contracts.
- Say what it raises. A new error class callers do not rescue is a new failure mode and belongs in
  5.2 too.
- List every reader and writer; most writers should not exist.
- Say what is deliberately private, and why in three words.
- Every public method traces to a requirement. Over fifteen lines means the object does two things.

**Did the contract change?** The column in 4.2 is never blank. A change is compatible only if every
existing caller, every row already in the database, every message already on the queue, and every
client already deployed keeps working with no edit.

| The change | Compatible? | Why |
|---|---|---|
| Add a new public method | yes | Nothing called it before. |
| Add an optional argument with a default | yes | Unless a subclass or test double defines the same method with the old arity. |
| Add a **required** keyword argument | **no** | Every existing call raises. The most common one marked compatible. |
| Change the return type where the happy path looks the same | **no** | `nil` to `[]`, a value to a raise: the caller's branches differ. |
| Add a value to an enum or a returned set | **no** | Exhaustive `case` and whitelist checks fall through. |
| Remove or rename an API field | **no** | Clients read it by name. |
| Add an API field | usually yes | Check strict parsing, schema validation, snapshot tests, and that PATCH accepts what GET emits. |
| Tighten a validation | **no** | Existing callers and existing rows that were valid now are not. |
| Change a job's argument list | **no** | Jobs enqueued before the deploy run after it. |
| Change a scope's default order | **no** | Anything using `.first` changes answer. |
| Make a public method private | **no** | Even when you believe nothing calls it. Prove it with a search and cite it. |
| Make a nullable column `NOT NULL` | **no** | Every writer that omits it and every row that has null. |

For every `no`, answer in 5.2 or 11: does the old client still work and for how long; what does the
in-flight job do; which deploy order is safe when caller and callee ship together. The answer is
often two merge requests, the additive one first.

**Naming.** Every part of a name maps to something real. No decorative adjectives, no coined
compounds, the domain's own words, one responsibility you can say without "and".

## Decision tables (section 6)

A decision table has one row per case, conditions on the left, the action on the right. It answers
one question with no gaps: for every combination of conditions that can happen, what does the code
do? You need one when a rule has more than one condition, has an exception, adds a guard, a flag, a
permission check or a boundary, or when two people gave different answers. One condition and two
outcomes is a sentence.

1. **Find the conditions.** Every "if", "unless", "when", "only", "except", "as long as" in the
   requirements. Then the ones nobody writes down: flag on? permission? record exists? soft-deleted?
   second run on the same record? value exactly at the boundary? collection empty? related record
   missing? which time zone? Write each condition with its values. A three-value condition is not a
   boolean.
2. **Count the combinations and write them in the caption.** Collapse cases a condition does not
   affect into one row with `any`. Keep the boundary row ("exactly now") apart from its neighbour.
3. **Prove it complete.** Expand every `any` and the count must equal the caption. No case may be in
   two rows with different actions. No blank: a value, `any`, `not applicable because <reason>` or
   `OPEN-n`.
4. **Make the actions observable.** "Refuse, reason `period_invoiced`, and write no charge record",
   not "handle it". Rows with the same action read identically.

An `OPEN-n` cell has one entry in section 10 with a named owner, the assumption you are working to,
and the cost if it is wrong. Every row names the requirement it serves; a row that serves none is
scope you added or a requirement you did not write down. Section 6.3 then maps requirement →
decisions → rows → test cases and catches three mistakes: a requirement with no rows and no cases,
a decision serving no requirement, a row with no case.

Over twelve rows, two rules are tangled. Split along the condition that appears in only some rows,
and make the second table's caption say which rows of the first it applies to. Keep the uncollapsed
table in the appendix.

## Call flow (section 7.1 and 7.2)

**7.1, the call tree**, is the shape, the same for every case. Start at the entry point section 3
named and write it in words above the block. One line per call, indented under the object that
makes it, in the order that object makes them. Write the object and the way into it:
`Billing::PeriodCutOff#open?`, `Charge#save!`. Every line ends with `NEW` (must be in 4.1),
`CHANGED` (must be in 4.2) or `unchanged`. Stop one call below the last object the change touches.
Leave out plumbing: parameter parsing, serializers that copy fields, logging, the transaction
wrapper. Thirty lines is the cap. If the change is reached two ways, draw two trees; five ways is a
finding for section 1.2.

This is not the blast-radius call graph. `call_graph.rb` in codebase-research reads code that
exists; this is the flow you are designing.

**7.2, the scenario traces**, are the behaviour, one per distinct path. Take the decision-table rows
and group the ones that walk the same calls in the same order into one scenario; split a scenario
the moment the calls differ. Eight is the cap. The label carries the id, what is true in that case in
words, the rows it walks and the cases that prove it:

```
**S2 — the billing period is already invoiced** (T1 row 2, proved by C3)
```

The diagram is a mermaid sequence diagram of at most 20 lines. `A->>B: method` calls, `B-->>A: what
it answers` answers with the value **and** why, `B--xA: what fails` for a raise or a refusal, and
`Note over B:` for what does not happen. No `alt`, `opt` or `loop`: a branch inside a diagram is two
scenarios drawn on top of each other.

Two cross-checks before handing over: every arrow is a line in the tree, and every decision-table
row is inside some scenario.

## Pseudocode (section 7.3)

One purpose: **to show the branches and the order the checks run in.** The order is a decision, and
prose carries it badly. Three blocks, twenty-five lines each, named after the real method.

In: the real class, method, column and flag names; the branches in the order they run, including
early returns; what each returns or raises; **the decision-table row on every branch**. Out: error
message text, logging and metrics, type guards that restate the signature, local variable plumbing,
query chains ("the most recent sent invoice" instead), loops that only iterate, anything you would
rename while implementing.

The annotation rule runs both ways: a branch with no row or case is invented or the table is
incomplete; a row on no branch is behaviour you specified and then did not describe.

Two tests: too vague if a reader who disagrees with the order cannot point at the line; too detailed
if you could paste it and almost run it.

## Test cases (section 8)

Section 8 is a draft of the tests, not the tests. Columns: id `C1`, `C2`…; what it proves, as
behaviour; level `unit`, `request`, `integration` or `system`; given, enough to set up without
asking; expect, including what must *not* have happened; requirement; and **would a wrong
implementation fail it?** with the wrong implementation named. A `no` means delete the case.

Where the cases come from, in order:

1. **One per decision-table row**, or a line in 8.2 saying why a row has none.
2. **Both sides of every boundary and the boundary itself.** Name the time zone when the boundary
   is a time.
3. **The cases silence hides:** empty or missing input; zero and one; the second call on the same
   record; the actor without permission; the flag off; rows that already exist; the related record
   missing; deleted between read and write; two at once; the old client and the job already on the
   queue. Look at all ten; the ones you rule out go in 8.3 with the reason.
4. **The requirement read literally.** Does any case check its "how we tell it is met" sentence?

Weak-test smells, each a `no` on its own: asserts a literal string, asserts a count, asserts a
serialised blob. Choose one level per case, the highest that can fail for the right reason; most
rows are unit, one or two request cases cover the contract.

**The existing tests are part of the specification.** Which existing test pins the behaviour you
are changing, with a path, or say that nothing does. Which will now fail (expected). Which will keep
passing when they should not: read each pinning test and ask whether it would still pass if the
change were wrong. Check the setup too: a factory that always sets the column you make conditional
hides your branch from the whole file.

## Simple Technical English (everywhere, section 1.1 hardest)

1. One idea per sentence. Around twenty words.
2. Active voice; name who does it. Present tense.
3. One word for one thing: pick "refuse" and use it everywhere.
4. Define every term and spell out every abbreviation the first time. In 1.1, do not abbreviate.
5. Every statement stands on its own. No "as described above", no "same as the row above".
6. No idioms, metaphors or business jargon. Numbers instead of adjectives.

Words that hide which thing does what, and that the checker reports as errors: "keyed off", "key
off", "re-key" (say what reads what and decides what), "carve-out" (exception), "re-stamp" (say
which column is written), "grain" (say which rows), "source of truth" (the record that decides).

Words with a plainer alternative, which the checker reports as warnings: "leverage" (use), "sunset"
(remove), "moving parts" (name them), "low-hanging fruit", "at the end of the day", "holistic",
"ideate", "orchestrate" (say which object calls which), "elegant", "robust", "seamless",
"non-trivial" (say the property, with a number), "simply", "obviously", "just" (delete). An
identifier copied from code is exempt; write it in backticks and say what it holds.

Self-containment: "Matches T1 row 1" fails; "The account is not paying by invoice, so the post is
allowed regardless of the billing period" passes. Sections get read out of order and rows get quoted
alone.

Read 1.1 out loud. If you run out of breath, split the sentence. If you have to point at something,
rewrite it. If you add a word that is not written down, that word is the sentence the summary is
missing.
