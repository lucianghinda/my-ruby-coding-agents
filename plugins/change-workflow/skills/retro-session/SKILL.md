---
name: retro-session
description: Use when the user asks for a retrospective on one coding session — "retro this session", "what should we change after that session", "retro yesterday's session in repo X", "look at session <id> and tell me what to fix". Reads the session's primary sources and suggests changes to the agent's environment (navigation pointers, checks, coding standards, steering and memory files, tool economy, no-op instructions, information access), each naming the exact file and change with evidence from the session, ordered by severity. Writes a draft to $NOTES_FOLDER/retros/ and applies nothing without the user's OK. NOT a review of the code written in the session, NOT a summary of a whole week (retro-week), NOT a handoff of unfinished work (handoff).
argument-hint: "[session: current (default) | id | transcript path | \"yesterday in repo X\"] [topic]"
disable-model-invocation: true
allowed-tools: [Read, Write, Grep, Glob, AskUserQuestion, "Bash(ruby *)", "Bash(agent-sessions *)", "Bash(git *)", "Bash(ls *)", "Bash(mkdir *)", "Bash(date *)"]
---

# retro-session — improve the environment from one session

The user asked for a **retrospective**. You suggest changes to the coding agent's **environment** so
future sessions go better: the files, checks, skills and memory around the agent, not the code it
wrote. Adapted from Matt Pocock's `retro` skill (MIT).

## Where it goes

`$NOTES_FOLDER/retros/<YYYY-MM-DD>-<topic>-session.md`, outside every repository. The date is the
day of the session; the topic is two to four kebab-case words naming the work. When `NOTES_FOLDER`
is not set, stop and ask; never pick a folder, and never write into a repository.

## Rules

1. **Draft only.** Write the retro file and present it. Apply no edit to any file until the user
   says which candidates to apply.
2. **Evidence from the session.** Every candidate cites where it happened: the session id plus the
   transcript line, a `path:line` in the repo, or the error text in a few words. No evidence, no
   candidate.
3. **Nothing sensitive in the notes folder.** No secrets, tokens, customer data, prompts pasted in
   full or copied code. Cite `path:line` instead and paraphrase what was said.
4. **Exact changes.** Each candidate names one file and the line to add, change or remove. "Improve
   the docs" is not a candidate.
5. **Managed files stay managed.** The delegation section between the installer's markers in
   `AGENTS.md`/`CLAUDE.md` and the installed agent files are rewritten by
   `my-ruby-coding-agents install`. Put a project-specific change in the agent's memory file
   instead, and mark a change to the gem's own templates as `upstream`.

## Steps

1. **Find the session.**
   ```bash
   PKG=<the base directory given when this skill was invoked>
   DIGEST="$PKG/../retro-week/scripts/session_digest.rb"
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where retros go}
   mkdir -p "$NOTES/retros"
   ```
   - **Current session (default):** you hold its conversation. For the tool errors, denials and
     tokens, find its transcript as the latest session of this agent in this repo:
     `ruby "$DIGEST" --list --from today --project "$(git rev-parse --show-toplevel)"`.
   - **An id or a path:** `ruby "$DIGEST" --session <id or path>`.
   - **"Yesterday's session in repo X":** `ruby "$DIGEST" --list --from yesterday --project X`.
     When more than one session matches, show the list and ask which one.

   When `--session` says the id matches more than one session, show the ids it names and ask which one.

   The script needs Ruby 3.2 or newer and the `agent_sessions` gem 0.5 or newer. When it prints
   `gem install agent_sessions`, tell the user that and stop; do not install gems yourself. When
   `$DIGEST` does not exist (this skill installed alone), use the gem's own command:
   `agent-sessions list --since 2d --json`.

2. **Read the primary sources.** Run `ruby "$DIGEST" --session <id>` for the digest, then open the
   transcript at the spots the digest points to (errors, denials, corrections, long tool runs).
   Do not read a large transcript whole; grep it for the error text or the prompt first.

3. **Read the environment the session ran in.** Only what the candidates need:
   - the repo's `AGENTS.md`/`CLAUDE.md` and the user's global ones, with their sizes;
   - `$NOTES_FOLDER/context/index.md` and `$NOTES_FOLDER/context/agents/<agent>.md` for each agent
     the session used or should have used;
   - the change-workflow skills and hooks the session touched;
   - the repo's own check command (`Rakefile`, `bin/ci`, `bin/setup`, `.github/workflows/*`) and
     its lint config.

4. **Look for candidates** in the categories below. Skip a category with nothing in it.

5. **Order by severity:** first what caused wrong or unsafe output, then what wasted the most time
   or tokens, then what was only awkward.

6. **Write the file** with the template below, then **present** it: the path, the top three
   candidates in one line each, and the question "Which of these should I apply?"

## Categories

- **Navigation.** Did the agent take long to find the right file, or miss a hidden link between
  files? A **navigation pointer** helps: one line in `context/index.md`, the repo's
  `AGENTS.md`, or the codebase notes in `$NOTES_FOLDER/codebase/`. *Use when* finding something
  took many calls.
- **Automated checks.** Could a check have caught the agent's mistake: a test, a RuboCop cop, a
  filesystem check, a hook? Read the repo's own check command and CI first, so a check that exists
  but is not wired in, or is silently broken, is the finding instead of a new one. A repo with no
  **guardrail** (no pre-commit hook and no CI job running its checks) is itself a finding. *Use
  when* the agent made a mistake a check could catch, or the repo has no guardrail.
- **Coding standards.** Should the reviewer get a new rule, or an old one removed or clarified?
  Classify the violation first. A **mechanical** one (a banned call, a fixed pattern, a file
  location) becomes a deterministic check: a custom cop, a hook or a CI job, whichever is cheapest
  in this repo. Default to the check over the rule. A **judgement call** goes to the standards the
  reviewer reads at review time, such as the reviewer's memory file in `context/agents/`. *Use
  when* a reviewer missed a mistake.
- **Delegation and agents.** Did the lead pick the right agent from the delegation guide, give it a
  clear brief, and get back what it needed? Did an agent ignore its memory file? The fix is a line
  in `context/agents/<agent>.md`, or an `upstream` change to the gem's template.
- **Memory and steering size.** Are `AGENTS.md`, `CLAUDE.md` or `context/index.md` imports large?
  Steering that belongs in a check or a reviewer's standards moves there. *Use when* a steering
  file is large, in the repo or the user's global scope.
- **Skills and hooks.** Did a change-workflow skill or hook misfire, block the wrong thing, or get
  skipped when it should have run? Name the skill or hook and the change.
- **Tool economy.** Were there expensive calls (huge outputs, repeated reads, slow commands) that a
  flag, a script or a narrower command would make cheaper? *Use when* a call cost a lot.
- **No-ops.** Lines in steering or memory files that change nothing the agent does. Removing them
  is a candidate. *Use when* the steering files are large.
- **Information access.** Was a crucial piece of information out of reach: logs, a read-only
  console, a service's docs, a CI log? *Use when* the agent had to guess.

## Implementation and review

Every change goes through implementation and review. The implementer carries the most context
pressure: it explores, writes code and debugs. The reviewer gets a diff and carries the least. So
coding standards belong with the reviewer, not in the implementer's steering.

## Files

- `CLAUDE.md`/`AGENTS.md` load into every session in the repo. Keep them sparse: mostly navigation
  pointers to other files.
- `$NOTES_FOLDER/context/index.md` loads into every Claude Code session through the guide file;
  the same rule applies.
- `$NOTES_FOLDER/context/agents/<agent>.md` is read by that agent before anything else. Put a rule
  there when only that agent needs it.
- Docs are reference files that other files point to. Look for an existing one before writing new.
- Skills hold knowledge an agent loads on demand (their description is always in context) or
  commands the user runs.

## Template

```markdown
---
created: <ISO 8601 UTC>
session: <agent> <session id>
repo: <repo name, or unknown>
type: retro-session
status: draft
---

# Retro: <topic>

## Session
<agent, repo, start -> end, goal in one line, outcome in one line>

## Candidates
<One entry per candidate, most severe first.>

### 1. <short title> — <category> — severity: high | medium | low
- **Evidence:** <session id + transcript line, path:line, or the error in a few words>
- **Change:** <file> — <the line to add, change or remove>
- **Why:** <what goes better next time>

## What worked
<Habits and files that helped and should stay.>

## Not changed
<Candidates considered and dropped, with the reason.>
```

## Pairs with

- `retro-week` — the same lens over every session of a week; it points here for a deep dive.
- `handoff` — when the session still has unfinished work, write that first.
