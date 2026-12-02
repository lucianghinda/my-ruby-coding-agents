---
name: handoff
description: Use when a session has unfinished work and its state must survive — "write a handoff", "save where we are", "I'm stopping for today", "before I switch branches", "context is getting long, save it", "hand this to another agent". Writes one handoff file with the goal, current state, key decisions, modified files, failed approaches, files to read, next steps and open questions, so a later session (Claude Code, Codex, or a person) continues without redoing the work. Saves to $NOTES_FOLDER/handoffs/ unless the request names another folder. NOT for one issue with options and no decision yet (open-decision), NOT for how code works today (codebase-research), NOT for finished work.
argument-hint: "[topic in a few words] [folder, when not NOTES_FOLDER/handoffs]"
allowed-tools: [Read, Write, Grep, Glob, "Bash(git *)", "Bash(ls *)", "Bash(mkdir *)", "Bash(date *)"]
---

# handoff — save where an unfinished session stands

Capture what the next session needs to continue, not everything that happened. The file is the
contract: any agent or person that can read markdown can resume from it with `handoff-resume`.

## Who runs it

The **main session**, the one that holds the conversation. What was decided and tried lives in that
conversation; a subagent starts with a fresh context and cannot see it.

## Where it goes

`$NOTES_FOLDER/handoffs/YYYY-MM-DD-<topic>.md`, outside the repository, so it never turns up in
`git status` or a commit. A folder named in the request wins for that run. When neither is set,
stop and ask; never pick a folder, and never write into the repository. Resumed handoffs move to
`handoffs/_archive/`.

## Rules

1. Every section is filled from this session. A section with nothing in it says `none`.
2. Cite code as `path:line`; never paste code, secrets, tokens or customer data into the file.
3. A fact someone checked in this session is stated plainly; something only said (by a person, a
   doc or the LLM) is marked `CLAIMED by <who>`; something nobody checked is `UNVERIFIED`.
4. When the remaining work is one undecided issue with options, run `open-decision` for it and link
   that file from Files to Read instead of copying the options here.

## Steps

1. **Pick the folder and gather mechanical state.**
   ```bash
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where notes go}
   DIR=$NOTES/handoffs   # or the folder the request names
   mkdir -p "$DIR/_archive"
   git rev-parse --show-toplevel; git branch --show-current; git rev-parse --short HEAD
   git status --porcelain; git diff --name-only
   ls "$NOTES"/open-decisions/*.md "$NOTES"/specs "$NOTES"/research 2>/dev/null
   date -u +%Y-%m-%dT%H:%M:%SZ
   ```
2. **Pick a topic slug.** Two to four lowercase kebab-case words, at most 40 characters, naming the
   work and not the ticket or branch: `stripe-webhook-retry`, not `fix-1234`. Match the style of the
   files already in `$DIR`. When a handoff with the same topic is still unrestored there, update it
   instead of writing a second one.
3. **Write `$DIR/YYYY-MM-DD-<topic>.md`:**

   ```markdown
   ---
   created: <ISO 8601 UTC>
   repo: <basename of the git top level>
   branch: <current branch>
   head: <short sha>
   trigger: manual
   restored: false
   topic: <slug>
   ---

   # Handoff: <descriptive title>

   ## Goal
   <What we are working on and why, 2-3 sentences.>

   ## Current State
   <Done, in progress, blocked. Bullets.>

   ## Key Decisions
   <"decision — why" bullets, with the alternatives rejected.>

   ## Modified Files
   <From git status / git diff.>

   ## Failed Approaches
   <What was tried and did not work, and why, so nobody repeats it.>

   ## Files to Read
   <Specs, research, open-decision files and code the next session reads first, as paths.>

   ## Next Steps
   <Numbered, most important first, each one concrete enough to start.>

   ## Open Questions
   <What needs the user's input before work can go on.>
   ```
4. **Confirm** in three lines: the file path, the goal in one line, and how many next steps and
   files to read it holds.

## Before compaction (Claude Code)

The plugin's hooks save a handoff on their own when Claude Code compacts a session: `PreCompact`
writes `$NOTES_FOLDER/handoffs/<date>-<topic>-compact-<session>.md`, one per session, with what git knows (repo, branch, head,
modified files) and marks every other section `<!-- to fill from the conversation -->`. After
compaction, `SessionStart` loads that file back and asks you to fill the marked sections at once,
from what you still know. Do that before any other work, and keep `restored: false`; a later
compaction of the same session refreshes the head and modified files and keeps what you wrote. Without
`NOTES_FOLDER` the hook writes nothing and says so. Codex has no compaction hook: run this skill
yourself there, and before you close any session with unfinished work.

## Pairs with

- `handoff-resume` — continue from a handoff in a new session.
- `handoff-list` — see the active and archived handoffs.
- `open-decision` — one issue with options and no decision yet; a handoff links to it.
