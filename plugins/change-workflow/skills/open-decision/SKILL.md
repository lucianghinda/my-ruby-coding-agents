---
name: open-decision
description: Use when a session has looked into a problem in the code, found several possible ways forward, and nobody can decide yet — "save what we learned", "write this down so we can decide later", "keep these options", "I can't decide yet, there are steps to do first", "park this issue", "where were we on X", "we ran the benchmark, update the decision", "we decided, close it". Saves one living markdown file per issue — the problem, the evidence with its source, every option, what is still unknown, and the ordered steps that lead to a decision — and updates the same file each time a step is done, until the decision is made and handed to change-spec. Saves to $NOTES_FOLDER/open-decisions/. Ruby/Rails first, works on any git repo. NOT research into how code works today (codebase-research), NOT the spec of a change already decided (change-spec), NOT the team's own process decisions (team/decisions.md).
argument-hint: "[the issue in a few words | a label of an earlier file | a transcript or summary path]"
allowed-tools: [Read, Write, Edit, Grep, Glob, AskUserQuestion, "Bash(git *)", "Bash(rg *)", "Bash(mkdir *)", "Bash(ls *)", "Bash(date *)"]
---

# open-decision — keep a decision that is not made yet

A session found a problem and some ways to fix it, but the decision needs more work first: a
measurement, a question to a person, a spike, more research. This skill writes that state down so
the next session — yours, a colleague's, another agent's — picks it up without redoing the work, and
without mistaking an idea the LLM offered for a fact someone checked.

One file per issue. It lives until the decision is made, then it points at the spec and stops
changing.

## Where it fits

`codebase-research` (how the code works today) → **`open-decision`** (what we could do, what we
still need to know, the steps to decide) → `change-spec` (the change we decided on). Each one links
to the one before it and never repeats it. Skip this skill when the decision is already clear: go
straight to `change-spec`.

## Who runs it

The **main session**, the one that holds the conversation. What was learned is in that
conversation; a subagent starts with a fresh context and cannot see it. A role that ends with
options and no decision (`rails_explorer`, `rails_implementer`, `advisor`) says `HANDOFF: open-decision — <issue>` and the main session runs this.

If the session that did the work is already closed, take its content from the argument: a pasted
summary, a transcript file, or notes. Say which source you used in the file's `Sources` line.

## Hard rules

1. **Every statement carries where it came from.** Use the labels from `codebase-research`
   (`references/evidence-rules.md` in that skill):
   - `path:line` — someone opened that line in this session or a cited document.
   - `CLAIMED by <who>` — a person, a doc, a ticket, or **the LLM in the session** said so.
   - `UNVERIFIED` — nobody looked. `ASSUMPTION` — we decided it.
   An option the LLM offered is `CLAIMED by the session`, never a fact, until a step checks it.
2. **Cite, never copy.** Point at code with `path:line` and describe it in words. No pasted code
   blocks from the repo, no secrets, no customer data, no log lines with personal data. The file
   lives outside the repo and may outlive access to it.
3. **Never delete an option.** An option that loses stays in the file, marked
   `ruled out YYYY-MM-DD — <reason, with its source>`. The next person will think of it again, and
   the reason saves them the work.
4. **Every option gets the same questions.** What it is, what it costs, what it risks, what it
   depends on, the evidence for and against, what is unknown. Always include "leave it as it is",
   with its own cost.
5. **Every step to decide names what it settles.** A step without "this rules out or confirms
   option X" is busy work: drop it or say what it would change.
6. **No recommendation is a decision.** You may write `Leaning: <option> — <why>` when the evidence
   points one way. Only the owner of the change decides; write `Decided` only when they say so in
   the session, and quote them.
7. **Link, never restate.** A research document, a spec, a ticket or an ADR gets a path or URL and
   one line on what it adds. Do not copy its content in.
8. **One file per issue.** Look for it before writing (step 1). A second file on the same issue is
   how two sessions end up deciding different things.

## Steps

1. **Find an earlier file.** Pick a short **label** (a slug, or the ticket id) and one to three
   key nouns. Then:
   ```bash
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where notes go}
   DIR=$NOTES/open-decisions
   rg -il '<label>|<noun one>|<noun two>' "$DIR" "$NOTES" 2>/dev/null | head
   ```
   Found the same issue → this is an **update**: read the whole file, then go to step 5.
   Found a related one → say how this issue differs, in one line, or update that one.
2. **Collect what the session learned.** From the conversation (or the source you were given):
   the problem and how it shows up, what was checked and where, every option discussed — including
   the ones dropped in passing, with the reason — and what nobody knows yet. Read again any file
   you are about to cite; a `path:line` from memory is `UNVERIFIED`.
3. **Pin what it is true of.**
   ```bash
   git rev-parse --show-toplevel; git rev-parse HEAD; git status --porcelain | head
   DATE=$(date +%Y-%m-%d); mkdir -p "$DIR"
   ```
   A dirty tree: say so in the file.
4. **Write `$DIR/<label>.md`** from `references/template.md`, section by section. No date in the
   file name: the path stays the same for the life of the issue. Then go to step 6.
5. **Update.** Change only what the session changed, and add one `Log` line for it:
   - a step done → its `Result` (with sources) and `Status: done`; move options it ruled out to
     `ruled out` with the reason; add the new steps it opened;
   - new evidence → add it with its label; turn a `CLAIMED` into a `path:line` when it was checked,
     or mark it `wrong:` with what was found instead;
   - a new option → add it with the same questions as the others.
   Update `Updated`, `Commit` and `Next step`. Never rewrite the file from memory.
6. **Close, when the owner decides.** Set `Status: decided`, fill `Decision` (their words, the date,
   which evidence settled it), and set `Next step` to `change-spec` with the label. The spec links
   back here; this file does not repeat the spec. `Status: dropped` works the same way, with why.
7. **Say what you wrote.** Reply with the path, the status, the options still open, and the one
   next step with who does it. When the next step is for someone else (a person to ask, a meeting),
   draft the question; never send it.

## Where files go

- The user decides where notes go, through `NOTES_FOLDER`. Open decisions always go in its
  `open-decisions/` subfolder. A folder named in the request wins for that run. If neither is
  set, stop and ask; never pick a folder yourself. Never write into the repository.
- Research documents are in `$NOTES_FOLDER/research/`, specs in `$NOTES_FOLDER/specs/`: link them.
- The owner is whoever decides the change: the user, or the person they name (a tech lead, the
  product owner). Questions for other people are drafts for the user to send.
- `chief_of_staff` lists the files with `status: open` or `deciding` in "what now", and logs a
  closed one in the week's `log.md` with its why.
- When decided: the change goes to `change-spec`. A decision others should know about also
  gets a line in `$NOTES_FOLDER/team/decisions.md` pointing here.

## What this skill does not do

- It does not research the code. If the facts are thin, the first step to decide is
  `codebase-research` on the named area.
- It does not plan the change, write code, or run the steps itself. Each step is done in its own
  session, then this skill records the result.
- It does not send, post or ask anyone. It drafts the question.
