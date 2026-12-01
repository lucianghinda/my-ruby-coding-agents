---
name: change-spec
description: >-
  Use when a change has been decided and needs writing down before any code exists — "write the spec for this", "write me a plan I can hand to an implementer", "a summary I can explain to my manager", "what objects will this create and change", "what is the public API of the new class", "does this break the existing contract", "give me the decision table", "draw the calling tree", "what calls what and when", "show me the flow for each case", "draft the test cases", "show me the pseudocode", "how do we verify each piece". Produces one document: a plain-words summary, numbered requirements, objects created and changed, the public interface of each new object, contract changes to existing ones, the decisions and their decision tables, a call tree of which object calls which, a sequence diagram per case, pseudocode, the main test cases, and a verify step per piece. Ruby/Rails first, works on any git repo. It is the planning step after the codebase-research document; the owner of the change approves the spec before any code, and the spec is the brief for `rails_implementer`. NOT research into how the code works today (codebase-research), NOT a choice still open between options (open-decision), NOT a review of code already written.
argument-hint: "[plain description of the change | --label slug]"
allowed-tools:
  - Read
  - Write
  - Edit
  - Grep
  - Glob
  - Bash(ruby *)
  - AskUserQuestion
  - Skill
  - "Bash(git *)"
  - "Bash(rg *)"
  - "Bash(ruby *)"
  - "Bash(mkdir *)"
  - "Bash(ls *)"
  - "Bash(date *)"
---

# change-spec — write the change down so someone else can build it

Produces one markdown document. It answers, for one change, the ten questions an implementer has to
answer before they can type:

1. In plain words, what is this and why does it matter? The part a developer can repeat to their
   manager without translating anything first.
2. What must be true when this is done? Numbered, testable requirements.
3. What exists today that this has to respect?
4. Which objects are created, changed, or deleted?
5. What is the public interface of each new object, and does any existing contract change?
6. What was decided, why, and which requirement does each decision serve?
7. For every rule with more than one condition, what is the action in every case?
8. Which object calls which, in what order, and which of those calls happen in each case?
9. Which test cases prove it, and which decision-table row does each one cover?
10. For each piece of the change, how do we verify it in development and in production?

**The order is fixed: requirements → what exists today → objects and decisions → interfaces → call
flow, logic and tests → build order and rollout → summary → check.** The interface is written after
the decisions because an interface written first serves nothing anyone asked for. The tests are
written after the decision tables because tests written first cover the cases you happened to think
of. The summary is written last and placed first because you cannot summarise a change you have not
specified yet.

Everything the skill needs is in this package: three references, no scripts.

## Hard rules

1. **Requirements get numbers before anything else gets written.** `R1`, `R2`, `R3`. A requirement
   whose check is not settled yet still belongs in the table: put an `OPEN-n` id in its "how we tell
   it is met" column and an entry in section 10. Only a sentence with no testable behaviour in it at
   all — a wish, or an instruction about how to build it — stays out.
2. **Every claim about existing code carries a `path:line` you opened.** Anything you did not open
   is **UNVERIFIED**. Anything you decided rather than read is **ASSUMPTION**, with what happens if
   it is wrong. Never assert that a method, column, service, or flag exists without seeing it.
3. **A decision-table cell is never empty.** If nobody knows the answer yet, the cell reads
   `OPEN-1`, or `OPEN-2`, and so on. That same id appears in the open questions with the question,
   who owns the answer, what we assume meanwhile, and what it costs if the assumption is wrong. An
   empty cell is a decision the implementer makes alone while writing the code.
4. **Every requirement ends in at least one test case.** Every branch of the pseudocode is either a
   decision-table row or a test case. A branch that is neither means you invented the branch or the
   table is incomplete. Both are findings.
5. **The spec says what, not how.** The interface listings, the call tree, the sequence diagrams
   and the pseudocode blocks are the exceptions, and every one of them is capped. If you are
   choosing local variable names, stop — that is the next job.
6. **Simple Technical English throughout.** One idea per sentence. Ordinary words. Every term
   defined the first time it is used. Every statement understandable on its own, with no "as
   described above".
7. **Say when you were told something untrue.** If a claim you were handed turns out to be false —
   "nothing else calls it", "the flag is already on", "that column is always set" — the correction
   goes in the spec itself, in one line, naming what you were told and what you found with a path.
   Not only in your notes, and not silently corrected. Doing the right thing quietly leaves the
   person who told you still believing it.
8. **Never invent a requirement without labelling it.** If the change only makes sense with a rule
   nobody stated, write the rule, mark it `ASSUMPTION`, and put it to the person who owns the answer.
9. **Every object you create or change is called by something in the call tree.** An object that
   appears nowhere in the tree is scope you added, a caller you have not decided on, or something
   reached another way — and the third one has to say what reaches it. The same goes the other way:
   a call marked as new or changed in the tree has to be in the object list.
10. **The plain-words summary contains no code.** No file paths, no class names, no `::`, no
    `#method`, nothing in backticks. It is the one part of the document that gets pasted into a
    message to someone who will never open the rest, so it has to work with no edits.

---

## Phase 0 — Resolve the inputs

1. **The change.** `$ARGUMENTS` is the change in plain text, with its done-when when the person
   asking has one (the task or ticket). Say back in one sentence what you understood
   before continuing. A request that holds several changes → list them and ask which one is in
   scope; spec one at a time.
2. **Repo and base.** The repo is the git root of the directory you are in; `--repo` overrides.
   Resolve the default branch to a SHA and record it. The spec expires when that branch moves, so the
   SHA goes in the header. No repo at all is a valid case — a brand new service. Say so in the header
   and expect sections 3 and 5.2 to be short.
3. **Prior work.** Look under the notes root for an earlier `-spec` folder with the same label, and
   for a `codebase-research` document about this area (in `$NOTES_FOLDER/research/`). An earlier spec: say whether you
   are revising it or writing a different one, and why. Decisions recorded in prior work are
   settled — cite them, do not re-open them. A research document replaces most of Phase 2.
4. **Output folder.** `PKG` is the base directory this skill was loaded from, which the invocation
   tells you; do not hardcode it. The document goes outside the repo, because a file in the working
   tree shows up in `git status` and ends up in someone's commit.
   ```bash
   PKG=<the base directory given when this skill was invoked>
   REPO=$(git rev-parse --show-toplevel)
   DATE=$(date +%Y-%m-%d)
   OUT=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where specs go}/specs/$DATE/<LABEL>-spec   # LABEL = a short slug
   mkdir -p "$OUT"
   ```
5. Confirm the change, the repo SHA, the prior work you are building on, and the output path back in
   one line, then start.

**Check readiness first.** If the goal is vague enough that you would have to invent behaviour to
write section 2, stop and ask the person who owns the change for the
missing done-when. A spec built on an unready change moves the guessing later and makes it look
settled.

## Phase 1 — Requirements, and nothing else yet

Write `$OUT/00-requirements.md`: the numbered requirement table and the out-of-scope list.
**Read the Requirements part of `references/writing-rules.md`.** Each requirement is one testable
sentence about observable behaviour, with where it came from and how someone can tell it is met.
"I decided this" is a legal source and must say so.

Then stop and show the user this table before writing anything else. This is the cheapest moment
to find out you are specifying the wrong change.

## Phase 2 — What exists today

Answer one question with evidence: **what is true in the code right now that this change has to
respect.** If a `codebase-research` document already covers the area, read it and cite it. If not,
do the minimum yourself:

1. **Find the entry point.** Where does this behaviour start today — a controller action, an API
   endpoint, a job, a listener, a rake task? Name it with a path. If the behaviour does not exist
   yet, name where its nearest sibling lives.
2. **Walk the path** from that entry point to the data, with Read and Grep. Write what it does now in
   plain words. You cannot specify a change to behaviour you cannot describe.
3. **Find what already exists.** Before deciding to create anything, search for the thing that may
   already do it — the service, the scope, the predicate, the concern. Record what you searched for
   even when you found nothing. This step removes more work from more specs than anything else here.
4. **Read this repo's own rules for this shape of change** — endpoint or API field, permission,
   feature flag, migration, bulk write, background job, listener, soft-delete scope, external call,
   service object. Start at the repo's `AGENTS.md`, `CLAUDE.md`, `docs/` and the guideline files they
   name. Name what you read.

**When the change reaches code other callers depend on, map every existing caller.** Run the
`codebase-research` package's `call_graph.rb --repo <repo> --target '<Class>'` on each object you
change. "No resolved callers" does not mean nothing calls it, so also search by string for listeners
wired by event name, jobs enqueued by class name, `send` and `constantize`. Every caller that must
change becomes a row in section 4.

Save as `$OUT/01-what-exists-today.md`.

## Phase 3 — Objects and decisions

**From here on you are writing the document itself, at `$OUT/spec.md`.** Copy the skeleton from
`references/document-shape.md`, paste the requirement table in as section 2, the out-of-scope list
as section 1.2, and the facts from Phase 2 as section 3, trimmed to five bullets.

Now sections 4 and 6 together, because each one changes the other: the decision about where the
rule lives decides whether there is a new object at all. **Read the Objects and Decision tables
parts of `references/writing-rules.md`.**

- **The decision list.** `D1`, `D2`, … Only decisions a reader would question. Each one names the
  requirement it serves, what was chosen, what was rejected and why, and what would flip it.
- **The decision tables.** `T1`, `T2`, … One per rule that has more than one condition. Every case
  has an action. Unknown actions are `OPEN-n`, never blank. The combination count goes in the caption
  so the table can be checked for completeness.

Then fill in section 6.3, which maps every requirement to its decisions, its decision-table rows and
its test cases. The test-case ids wait for Phase 5.

## Phase 4 — Interfaces

Section 5, now that the decisions are settled. Every new object's initializer arguments and public
methods are written out with their types and what they return, including the empty answer. Every
existing object you touch has an explicit yes or no on whether its contract changed, and the
compatibility table in the reference decides it. A blank in that column is the most expensive blank
in the document.

## Phase 5 — The call flow, the logic, and the tests that pin it

Do these three together, because each one checks the others. **Read the Call flow, Pseudocode and
Test cases parts of `references/writing-rules.md`.**

- **7.1 the call tree:** the entry point, then one line per call under the object that makes it, in
  the order it makes them, every line marked `NEW`, `CHANGED` or `unchanged`. Draw it from the code
  you read in Phase 2, not from memory.
- **7.2 the scenario traces:** one sequence diagram per distinct path through that tree, labelled
  with what is true in that case, the decision-table rows it walks and the test cases that prove it.
  A scenario is a path, not a table row.
- **7.3 pseudocode:** at most three blocks for the logic the prose cannot carry. Real names, the
  branches in the order they run, the decision-table row on every branch.
- **8 the test cases:** `C1`, `C2`, … Every requirement covered. Every decision-table row covered or
  excused in 8.2. Every case answers "would a wrong implementation fail this?", and a `no` means
  delete the case. Then 8.3, what you are deliberately not testing, with the reason.

Cross-check: every pseudocode branch is a table row or a test case; every arrow in a diagram is a
line in the tree; every table row sits inside some scenario. Then go back to 6.3 and fill in the
case ids.

## Phase 6 — Build order, verification, risks and rollout

**Section 9** is numbered pieces in the order to do them. Each piece leaves the application working
and has its own verification: in development, in production, and for one bad record. The three
production questions are always the same: **does it work, how often does it run, how many fail.**
Answer them with the mechanism this repo already uses, cited with a path. A piece that has no caller
yet writes "nothing yet — this piece has no caller"; anywhere else, "nothing yet" means the piece is
not finished.

**Section 10** carries the risks, the corrections, and one line per `OPEN-n` with the question, the
owner, what we assume meanwhile, and the cost if that assumption is wrong. Write "none" under a
heading with nothing in it rather than deleting the heading.

**Section 11** is migration order, backfill, feature flag, deploy sequence and how to undo it.
"Nothing special — one merge request, no migration, no flag" is a complete answer when it is true.

## Phase 7 — Write the summary, then check the document

**Now write section 1.1, the plain-words summary.** Five questions, one or two sentences each, 200
words at most: what is the problem, what are we going to do about it, who will notice the difference
and what will they see, what is the risk if we get it wrong, how big is it. The test is a person: a
developer who has never seen this codebase reads it and can explain the change to their manager
without asking you anything. Read it out loud before you accept it.

**Then run the checker on the draft** and fix every error it prints, rerunning until it exits 0:

```bash
ruby "$PKG/scripts/spec_check.rb" "$OUT/spec.md"
```

It checks what a script can check: every section of the skeleton present and in order with the
header lines filled; the prose under 1,200 words and every capped part under its cap; section 1.1
with no code, path or backtick; no placeholder phrase such as `TBD`, "handle edge cases" or "as
appropriate"; no empty table cell; no `OPEN-n` missing from section 10 or listed there without an
owner, an assumption and a cost; every requirement with a decision and a test case; every created
object with an interface listing and every changed object with a contract answer; every object in
section 4 in the call tree and every `NEW` or `CHANGED` line in section 4; every scenario with its
rows, its cases and a diagram; every piece with a verify step. Each finding prints as
`L<line> <code> <message>`; `references/self-check.md` says what each code means and what to do.
Warnings do not fail the run. They are places to look, not things to silence.

Then check what the script cannot, and record both results as `$OUT/02-self-check.md`:

- Every `path:line` exists at the base SHA. Open them.
- Every citation supports the sentence it sits under, not something adjacent.
- Every decision table is complete: no combination of its conditions is missing.
- Read 1.1 out loud to someone outside the codebase. A question they ask is a sentence it lacks.

**Then read `references/quality-bar.md` and answer every question.** This skill's checks ask
whether the document is complete; that file asks whether the design is right. Both are needed.

**The appendix** takes anything that backs a claim but slows down reading: the full reference lists,
the counts, the guideline files you read, the call graph, any decision table you collapsed.

## Phase 8 — Hand it over

Report: the folder path, how many requirements, how many are `OPEN`, how many objects are created
and changed, whether any existing contract breaks, and the open questions that need someone else's
answer. Then give the user `$OUT/spec.md`.

If the change is large, touches money, permissions or data migration, offer a second opinion: ask
Codex (or Claude Code, whichever did not write the spec) to read `spec.md` against the repo and
report what is missing, what is unverified and what would break. Record the outcome in the header
as `Reviewed by: self-check` or `Reviewed by: self-check + <tool>`.

**Local files only.** Do not commit, push, or post the document anywhere. Give the owner
the path; `chief_of_staff` logs it.

---

## The budget

**The explaining prose is capped at 1,200 words.** The interface listings, decision tables, test-case
tables and pseudocode are the deliverable, not padding, so they are not counted. Each has its own
cap: 200 words for the plain-words summary, 15 lines per object interface, 30 lines for the call
tree, 8 scenario traces of 20 lines each, 3 pseudocode blocks of 25 lines, 12 rows per decision
table. Over the prose budget means you explained something twice, you put evidence in the body, or
the change is too big for one document. Say which.

## Output folder

```
00-requirements.md          the numbered requirements, agreed before anything else was written
01-what-exists-today.md     what is true in the code now, with path:line
02-self-check.md            the check answers, including the ones that came back clean
spec.md                     ← the deliverable
```

## References

| File | What it is for |
|---|---|
| `references/document-shape.md` | The reader, the budgets, what the document may not contain, the skeleton, one worked example. |
| `references/writing-rules.md` | Requirements, objects and interfaces, decision tables, call flow, pseudocode, test cases, Simple Technical English. |
| `references/quality-bar.md` | The design questions: minimum change, object placement, repo rules, observability, debuggability, existing tests. |
| `references/self-check.md` | Every code `scripts/spec_check.rb` can print, what it means and what to do about it. |

## Scripts

| Script | What it does |
|---|---|
| `scripts/spec_check.rb <spec.md>` | Checks a finished spec: sections, budgets, placeholders, empty cells, cross-references between requirements, decisions, objects, call tree, scenarios, tests and pieces. Exit 0 when there are no errors. Ruby stdlib only. Tests: `ruby -Itest -Iscripts/lib -e 'Dir["test/*_test.rb"].each { \|f\| require File.expand_path(f) }'` from the skill folder. |

## Notes

- **The repo's own rules beat anything in this package.** Where this skill disagrees with the
  repo's `AGENTS.md`, `CLAUDE.md`, `docs/` or one of its own skills, they win; fix this skill.
- **`call_graph.rb` lives in the codebase-research package.** This skill's only script is the
  checker above.

## When not to use

- The change is not decided yet, or its done-when is missing → ask the owner of the change
  before writing a spec.
- A whole epic rather than one change → split it first, then one spec per change.
- You do not yet understand the code you are about to change → `codebase-research`.
- The code is already written → a code review, not a spec.
