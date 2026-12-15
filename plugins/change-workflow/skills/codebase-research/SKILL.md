---
name: codebase-research
description: Use when you are about to change code you do not fully understand yet and need the ground truth first — "how does X work in this repo", "research this area before I change it", "what am I dealing with here", "map this subsystem", "I need to understand the current behaviour", "what constrains a change here", "write up how this works". Produces one cited, verified markdown document about how the code works TODAY and what a change there has to respect. Ruby/Rails first, works on any git repo. The plan comes next, from change-spec; it also works on its own. NOT a plan for the change, NOT saving options for a decision not made yet (open-decision), NOT a review of code already written.
argument-hint: "[the area or question] — what you need to understand before you change it"
allowed-tools: [Read, Write, Edit, Grep, Glob, Agent, AskUserQuestion, Skill, "Bash(git *)", "Bash(rg *)", "Bash(ruby *)", "Bash(mkdir *)", "Bash(ls *)", "Bash(date *)"]
---

# codebase-research — the checked map of how it works today

Produces one markdown document that a developer who has never seen this code could read before
changing it: how the area works now, what a change there has to respect, and what is still
unknown. Every statement points at a `path:line` that someone has resolved.

The order matters and does not change: **frame the question → declare what you will cover → send
bounded agents at it → get the structure and the history → check the findings → write it → let
independent checks attack it → correct and hand over.**

Two things this is not, and both matter:

- **It is not a plan.** It says what is, never what to do. The moment research starts
  recommending, it stops being something you can check and becomes an argument. The plan is the
  next step (`change-spec`), and it is better when it starts from facts somebody
  has already verified.
- **It is not a summary of what you already believe.** A document written before the map is a
  document about the code you remember. Every claim in it has to have been read.

Everything the skill needs travels inside this package: six references and three scripts.

## Hard rules

1. **Document what is, not what should be.** No recommendations, no critique, no theories about
   root cause, no refactoring ideas — unless the person asking explicitly asked for them. When you
   find something that looks wrong, you still record it, but only as an observation with citations
   under "Things that surprised me": *"`A` and `B` disagree about `X` (`path:line`, `path:line`)"*.
   Never *"this should be fixed by…"*. That one section is the entire outlet; keep it out of the
   descriptive body.
2. **Every claim about code carries its source, inline.** A `path:line` someone actually opened.
   Anything else gets a label and keeps it: `UNVERIFIED` (nobody opened it), `CLAIMED by <source>`
   (a doc, a ticket, a commit message, or a person said so), `ASSUMPTION` (you decided it). Never
   assert that a method, column, service, flag, or table exists without having seen it.
3. **Code is the primary source. Everything else is secondary.** A README, a guideline file, a
   ticket, a commit message, a colleague, a prior research document — all of them describe what
   someone intended or remembered. Use them, label them, and verify anything load-bearing against
   the code. A secondary source that turns out to be wrong is itself a finding worth writing down.
4. **Never grep to answer "what calls this"; always grep to answer "what does this repo say about
   it".** Structure comes from Rubydex, because grep finds the name in a comment, in another
   namespace, and in a fixture. But comments, guideline files, and config are only findable by
   string search, and that is often where the rule a change must not break is written.
5. **Coverage is declared, not implied.** Every area in the contract ends as `covered` or
   `skipped — <reason>`. "I looked at the main files" is not coverage. An area that returned
   nothing is a recorded result, not silence.
6. **Do not write the change and do not plan it.** The boundary: naming the constraint a change
   has to respect is research; naming the change is the plan. If you are writing "add a column"
   or "we should extract a service", stop — that is the plan (`change-spec`).
7. **Say when you were told something untrue.** If a claim you were handed turns out to be false —
   "nothing else calls it", "the flag is already on", "this is only used by the admin panel",
   "there is a service for that" — the correction goes in the **document**, in one line, naming
   what you were told and what you found, with a path. Not only in your notes, and not silently
   fixed. Correcting it quietly leaves the person who told you still believing it, and they will
   repeat it on the next ticket.
8. **The document expires, so it says what it was true of.** The commit SHA goes in the
   frontmatter and in the header. A research document with no commit is a rumour.

Rules 2 and 3 are the ones that get quietly dropped under time pressure, and they are what makes
the document worth anything. **`references/evidence-rules.md` holds the full scheme** — what counts
as a primary source, the four labels and when each applies, the three levels of structural
evidence, and how to write a citation. Read it before Phase 2, and give it to anyone maintaining
this skill.

Read-only throughout. Nothing in the repository changes except the document itself.

## Two sizes — pick one out loud, and say which you ran

| | **Narrow** | **Broad** |
|---|---|---|
| When | One area, you can already name the files, one or two decisions hang on it | You cannot yet name the files, or more than one subsystem is involved, or the answer decides an approach |
| Contract | 2–3 areas | 4–10 areas; more than 12 means the question is too big — split it and say so |
| Agents | 1–3 | one per area |
| Audit | citations script + the coverage pass | citations script + both audit passes |
| Document | 800 words of body | 2,000 words of body |

Choosing narrow is fine. Choosing narrow *silently* is not: the document's coverage section says
which size ran and what the smaller audit leaves unchecked.

---

## Phase 0 — Frame the question

0. **Search what you have already written. Before anything else.** Pick a short **label** (a
   slug for the change, or a ticket id when there is one) and **one to three main concepts** — the
   nouns a document about this would be titled with (`subscription billing period`, `coupon redemption`).
   Then look for earlier documents in the notes root and in the repo's own notes folders:
   ```bash
   PKG=<the base directory given when this skill was invoked>
   REPO=$(git rev-parse --show-toplevel)     # this repo; pass another path only when asked
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where research documents go}/research
   rg -il '<label>|<concept one>|<concept two>' "$NOTES" "$REPO/docs" "$REPO/.research" 2>/dev/null
   git -C "$REPO" log --oneline -i --grep '<label>' | head
   ```
   **The user decides where documents go, through `NOTES_FOLDER`.** Research always goes in its
   `research/` subfolder. A folder named in the request wins for that run. If neither is set, stop
   and ask; never pick a folder yourself.

   **If anything comes back, stop and read those documents before you research anything.**
   Then say out loud which of these you are doing, and why:
   - *nothing to add* — the question is already answered; cite the document and stop. This is a
     real and good outcome, not a failure.
   - *update* — the earlier document is right but stale; re-run against the current commit and
     revise **that** document rather than writing a rival one.
   - *different question* — name in one line how your question differs from what is already
     written. If you cannot, it is not a different question.

   Skipping this step is how one change got the whole pipeline run twice, days apart, producing
   two documents that disagreed. The check costs seconds. A commit on the default branch that
   names the label means the code you are about to map may already contain the change.

1. **The subject.** `$ARGUMENTS` is plain text: the area, the question, or an item
   from the week plan with its done-when. That is the subject; say back in one sentence what you
   understood before continuing.
2. **Read what was named, in full, before anything else.** If the request points at files, a
   ticket, a spec, or a prior document, read them completely — no offset, no limit, in your own
   context, before you decompose anything or send a single agent. A decomposition built on a
   skim sends five agents at the wrong question.
3. **What you will have to decide.** List the 2–5 questions the change will force someone to
   answer — *"does this belong on the subscription or the account?"*, *"is the existing service reusable
   or does it assume monthly?"*. **This research does not answer them.** Its job is to make them
   answerable, and each one tells you what evidence is worth gathering. Anything the code cannot
   settle is a question for a person, and it belongs in Open questions from the start.
   *No change in mind, just understanding?* Say so, skip this, and the document says it was written
   without a change in view — a reader needs to know that, because the map was not aimed anywhere.
4. **Where it goes, and what it is true of.** Pin the commit and check the tree:
   ```bash
   git -C "$REPO" rev-parse HEAD            # goes in the frontmatter and the header
   git -C "$REPO" status --porcelain        # a dirty tree: say so in the document
   DATE=$(date +%Y-%m-%d)
   WORK=$NOTES/$DATE/<LABEL>-research       # the document, notes, agent returns, audit output
   mkdir -p "$WORK"
   ```
   **The document goes to `$WORK` by default.** The reason: a document dropped in a git working
   tree turns up in `git status` and eventually in someone's commit. Only if the user asks for the
   document in the repo, use the repo's existing notes folder, else `docs/research/`, and say
   whether that path is gitignored. Working files never go in the repo.
   Do not hardcode `$PKG`: use the base directory the invocation gave you, so the references read
   are the ones of the copy in use.
5. **Prior research.** Already done in step 0, and the decision you made there — nothing to add,
   update, or different question — goes in the document header so a reader knows this was not
   written in ignorance of the earlier one. Cite what you read. Do not trust it: each was pinned
   to an older commit, so re-check anything a decision now hangs on and say in one line when it
   has expired.
6. Confirm back in one line: the question, the decisions it serves, the repo and commit, the size
   you are running, and where the document will land.

## Phase 1 — The coverage contract

**Read `references/coverage-contract.md` and follow it.** This is the phase that makes the
document checkable rather than merely confident: it is the difference between "I researched the
renewal flow" and a list a colleague can point at and say *you missed this*.

Find where the terms live before you draw boundaries:

```bash
rg -c -i 'renewal_auto|billing period' "$REPO" --glob '!log/**' --glob '!tmp/**' | sort -t: -k2 -nr | head -40
```

Read the counts in four groups — code, specs, wiring (config, YAML, initialisers, routes) and
prose (markdown, comments). Three things decide the contract on their own: a term with prose hits
and no code hits means the code calls the thing something else and you must find that word first;
a directory with code and no specs is a finding you will need later; and the top-level directories
with zero hits are your out-of-scope list, already written.

Write `$WORK/01-coverage.md`. Every row needs an ID, an exact path boundary, the decision it
serves, and a status. No row called "everything else".

**The contract is also the work list Phase 2 hands out**, which gives the boundary rule teeth: a
boundary you cannot hand to an agent as a path is not a boundary. "The invoicing service layer"
fails; `app/services/invoicing/**/*.rb` works.

## Phase 2 — Bounded parallel research

**Read `references/subagent-briefs.md` and use the briefs in it verbatim.** They are written for
the generic `Explore` and `general-purpose` agents, so nothing here depends on custom agent types
being installed.

Three kinds of agent, in this order:

| Agent | Answers | Returns |
|---|---|---|
| **locate** | where does this live | paths and names, no explanation |
| **read** | how does it work today, step by step | a numbered walk, `path:line` per step |
| **pattern** | how does this repo already do this kind of thing | two or three real examples, quoted, with paths |

Run `locate` first — it is cheap and wide. Then `read` on what it found, which is expensive and
narrow. Then `pattern` where the change will need something to copy. Do not send a `read` agent
at an area whose files you cannot yet name.

One agent per area, boundaries exactly as the contract states them, all launched in one message so
they run concurrently. An agent may **note** that something crosses into another area, and must not
follow it. Every returned fact carries a `path:line`. `skip` is a valid, useful return.

**You do not deep-read in this phase.** Your job is the synthesis; the agents spend the context.
The exceptions are the files named in the request, which you already read in Phase 0, and anything
load-bearing you verify yourself in Phase 4.

Save the returns verbatim as `$WORK/02-agents/<area-id>.md`. Verbatim matters: when the audit
later disputes a fact, you need to know whether the agent got it wrong or you did.

## Phase 3 — Structure, wiring and history

**Read `references/rubydex-for-research.md` and follow it.** Three layers, and the document has to
keep them visibly apart because a reader needs to know how much to trust each one.

**Structure.** For every object a change here would touch:

```bash
ruby "$PKG/scripts/call_graph.rb" --repo "$REPO" \
  --target 'Billing::RenewSubscription'
```

Method-level callers and callees with lines, in-repo ancestors, descendants, and constant-level
references split into specs versus everything else. Indexing a large Rails app takes seconds.
Target the class, not the method — `Foo.new(args).call` attributes the edge to `.new`, so asking
about `Foo#call` reports nothing while its real callers sit under a sibling.

**"No resolved edges" never means "nothing calls this."** It means the type resolver could not
prove one. Say it that way, and fall through to the string sweep.

**Wiring.** The string sweep, for everything reached without naming the constant: listeners wired
by event name, jobs enqueued by string class name, `send` / `constantize`, single-table-inheritance
`type` columns, serializers exposing a field by convention, SQL, factories. This is the one place
grep is the right tool.

**Warning comments.** In the files at the centre and their enclosing module, search for `TODO`,
`FIXME`, `HACK`, `XXX`, `NOTE` and phrases like `not a good idea`, `temporary`, `for now`, `legacy`,
`workaround`, `currently used`. Quote each one that bears on the question with its `path:line`. A
comment saying a path is known to be wrong is often the rule a change must not make worse.

**History.**

```bash
ruby "$PKG/scripts/history.rb" --repo "$REPO" \
  --file <the two or three files at the centre> --dir <the area> --since 1.year
```

When it appeared, who has touched it, the ticket ids in the messages, which file in the area churns
most, and whether any commit bothered to explain itself. Read it under one rule: **a commit
message is a claim about intent by a named person on a known date.** It is evidence about *why*,
never proof about *what*. Label it `CLAIMED by commit abc1234 (2025-03-11)`.

**Written rules.** The repo's own guidelines are the highest-value secondary source, because they
state the constraint a change must not break. Start at the repo's `AGENTS.md`, `CLAUDE.md`, `docs/`
and the guideline files they name. Name what you read. Do not summarise a guideline you did not open.

Save as `$WORK/03-structure.md`, then **feed it back into the contract by appending, not
overwriting.** A caller nobody's area covers is a new contract row. If Phase 3 added rows, Phase 1
was incomplete — that is the normal outcome and the reason this phase exists. Keep the record of
what the first pass missed; it is evidence about how much the structural layer earned.

## Phase 4 — Check the findings before they become a document

**You** do this, not an agent. A fact promoted into a document acquires an authority it has not
earned yet.

1. **Open the line.** For every fact a decision hangs on, read the cited `path:line` yourself and
   confirm the fact is what the line says. Not the file — the line.
2. **Reject, narrow, or demote** anything vague, duplicated, or that reads intentional behaviour
   as accidental. An agent's confident summary of a method it half-read is the specific failure
   this catches.
3. **Deduplicate** and give each fact one owning area, so two sections cannot later disagree.
4. **Close the contract.** Every row `covered` or `skipped — <reason>`. A thin area is either
   accepted in writing or gets a second bounded agent.
5. **Write down what you rejected.** A rejected finding is coverage too, and the next person will
   otherwise find it and think you missed it.

Save as `$WORK/04-checked.md`.

## Phase 5 — Write the document

**Read `references/doc-template.md` and follow it.** Keep to the word budget, make every statement
stand on its own, and define every term the first time it is used.

Write the document to the path Phase 0 resolved. Keep a copy of this first version as
`$WORK/05-draft.md` — the audit needs something to compare against.

## Phase 6 — Audit the document

**Read `references/audit-passes.md` and follow it.** Two checks, in this order, because the first
is cheaper and catches things the second would waste its effort on.

**1. Citations, mechanically.**

```bash
ruby "$PKG/scripts/verify_citations.rb" --doc <the document> --repo "$REPO" --show-ok
```

Resolves every `path:line` and prints the line it landed on. Exits non-zero if any citation points
at nothing. **A broken citation must not reach the reader** — it still reads as evidence.

It reports four other things, and the second one is the reason this script exists:

- citations that do not resolve at all, with the real path when only the directory was dropped;
- **citations that resolve to a real line, where the words of the claim are on a different line.**
  This is the defect that survives everything else: the line exists, so the citation looks checked,
  and it is one or two off;
- citations pointing at line 1 of a long file, which are file mentions with a line number attached;
- paths named with no line at all, and bullets that assert something and cite nothing.

Still read the `--show-ok` output rather than only the exit code. The word check catches the cases
where the claim and the line disagree about a *name*; it cannot catch the ones where they disagree
about the *logic*, and only reading them side by side finds those.

**2. Two fresh Claude passes.** Subagents that did not do the research, one per lens: coverage, and
unverified claims. Prompts are in the reference. Narrow size runs the coverage pass only; say so.

Save each return verbatim as `$WORK/06-audit/<lens>.md`, for the same reason the agent returns are
kept: when you reject a finding you need to be able to show what it actually said.

When the coverage pass finds a real gap, **add a contract row and research it.** Do not hide it by
widening a row already marked covered.

## Phase 7 — Correct, then hand over

Write `$WORK/07-audit.md`:

```markdown
# Audit — <topic>
repo <name> @ <sha12> · citations: <N checked, M broken and fixed> · passes: <which ran>

## Verdict
<ACCURATE / ACCURATE WITH CORRECTIONS / MISLEADING / WRONG> — <why, one sentence>

## Corrections applied
| Where in the document | Raised by | What was wrong | What it says now |

## Not applied
- <finding> — why not
```

Then apply every accepted correction to the document and set its frontmatter `status: verified`.
Every rejected finding gets one line saying why. **A finding you silently dropped is a finding you
will meet again**, from the reviewer, at the worst moment.

Report to the user: the document path, the answer to their question in three sentences, how many
citations were broken and fixed, the open questions that need a person, and the next step — with a
research document in hand, the plan starts from verified facts instead of
rebuilding the map.

**Local files only.** Do not commit, push, or post it. If the path is inside the repo and not
gitignored, say so plainly so the user can decide.

## Follow-up questions later

Append to the same document; do not start a second one that disagrees with the first. Add a
`## Follow-up — <date>` section, **re-pin the commit** in it (the code has moved since the header
was written), update `last_updated`, and re-run the citation check over the whole file — the
original citations may have expired.

---

## Output

```
$WORK (<notes root>/<date>/<label>-research/, or the repo folder the user asked for)
  <date>-<label>-<topic>.md    ← the deliverable
  01-coverage.md      the contract: areas, boundaries, statuses
  02-agents/          one file per area, agent returns verbatim
  03-structure.md     call graph, string sweep, history, written rules
  04-checked.md       what you verified yourself, and what you rejected
  05-draft.md         the version the audit saw
  06-audit/           one file per audit lens
  07-audit.md         verdict, corrections, what was not applied
```

## Notes

- **The scripts are stdlib-only** except `call_graph.rb`, which needs the rubydex gem — no bundle
  and no particular working directory, because it chdirs to `--repo` itself. Without the gem it
  degrades to string evidence and says so, and the document must repeat that.
- **`call_graph.rb` is also what a planner can use** when a plan needs every
  existing caller of the objects it changes. Keep its flags stable.
- **Tests are Minitest, no gems:** `ruby -Itest -Iscripts/lib test/<file>_test.rb`.
- **A broad run is long** — several parallel agents, then a citation check and two audit passes.
  If the person asking would rather keep working, run the whole skill in a background agent and
  hand back the document path and the three-sentence answer when it is done. Ask before doing
  that: a background run cannot come back to them with the Phase 0 questions, so the framing has
  to be settled first.
- **The repo's own rules beat anything in this package.** Where this skill disagrees with the
  repo's `AGENTS.md`, `CLAUDE.md`, guideline files or its own skills, they win; fix this skill.

## When not to use

- The change is already decided and you need the build plan → `change-spec`.
- The feature or product shape is still open → that is product work, not research.
- The code is already written → `coherence-reviewer`, `security-reviewer` (`my-agents:coherence-reviewer`, `my-agents:security-reviewer` when they come from the `my-agents` plugin in Claude Code) and the repo's own reviewers.
- Something is broken in production right now → research is for a change you are choosing to
  make, not for an incident.
- You want opinions about how the code could be better — this skill will not give them, by design.
