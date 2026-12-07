---
name: retro-week
description: Use when the user asks for a retrospective over a week of coding sessions — "weekly retro", "retro this week", "retro last week", "what went wrong across my sessions from Monday to Wednesday", "what should we change after this week". Reads every Claude Code and Codex session in the week through a digest script (agent_sessions gem) and drafts learnings, skill updates, memory and steering updates, new checks or hooks, repeated friction across sessions, and what worked, grouped by theme and ranked by frequency times cost, each linked to its sessions. Writes $NOTES_FOLDER/retros/<YYYY>-W<NN>.md and applies nothing without the user's OK. NOT a retro on one session (retro-session), NOT the week's plan or work log (chief_of_staff).
argument-hint: "[this week (default) | last week | YYYY-Www | YYYY-MM-DD..YYYY-MM-DD] [--all-agents]"
disable-model-invocation: true
allowed-tools: [Read, Write, Grep, Glob, AskUserQuestion, "Bash(ruby *)", "Bash(git *)", "Bash(ls *)", "Bash(mkdir *)", "Bash(date *)"]
---

# retro-week — what a week of sessions says about the environment

The user asked for a **weekly retrospective**. Read every session of the week as a digest, find what
keeps going wrong and what keeps working, and draft changes to the agent's **environment**: skills,
memory and steering files, checks and hooks. Not the code the sessions wrote.

The user starts this skill; the model never does (`disable-model-invocation: true`, and
`allow_implicit_invocation: false` for Codex). It reads every session on the machine for the week,
across all repositories, which costs tokens and can touch work the user did not mean to bring into
this conversation.

## Where it goes

`$NOTES_FOLDER/retros/<YYYY>-W<NN>.md` for an ISO week, `retros/<from>..<to>.md` for a date range.
When `NOTES_FOLDER` is not set, stop and ask; never pick a folder, and never write into a
repository. When the file exists, update it instead of writing a second one.

## Rules

1. **Draft only.** Write the retro file and present it. Apply no edit until the user picks which
   proposals to apply.
2. **The digest is a lead, not evidence.** A finding rests on what a transcript shows. Open the
   transcript at the spot before you claim more than the digest line says.
3. **Link every finding to its sessions** by agent and session id (the first 8 characters are
   enough), so the user or `retro-session` can open them.
4. **Nothing sensitive in the notes folder.** No secrets, tokens, customer data, full prompts or
   copied code. Paraphrase, and cite `path:line` for code.
5. **Managed files stay managed.** The delegation section between the installer's markers and the
   installed agent files are rewritten by `my-ruby-coding-agents install`. Propose a line in
   `context/agents/<agent>.md` instead, or mark a change to the gem's templates as `upstream`.

## Steps

1. **Set up and read the digest.**
   ```bash
   PKG=<the base directory given when this skill was invoked>
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where retros go}
   mkdir -p "$NOTES/retros"
   ruby "$PKG/scripts/session_digest.rb"                  # the current ISO week
   ruby "$PKG/scripts/session_digest.rb" --last-week
   ruby "$PKG/scripts/session_digest.rb" --week 2026-W48
   ruby "$PKG/scripts/session_digest.rb" --from 2026-11-30 --to 2026-12-02
   ```
   The default agents are Claude Code and Codex; `--all-agents` reads every agent installed on the
   machine, and `--agents claude` narrows it. For a long week, run `--list` first, then digest per
   `--project`, or lower `--max-prompts`. `--json` gives the same data as JSON.

   The script needs Ruby 3.2 or newer and the `agent_sessions` gem 0.5 or newer, which comes with the
   `my-ruby-coding-agents` gem. When it prints `gem install agent_sessions`, tell the user that and
   stop; do not install gems yourself. A session the gem cannot read is listed as `skipped` and the
   rest still run; name the skipped ones in the retro.

   Each digest block holds the agent, project, start and end time, the user's prompts (truncated),
   tool calls by name, failed calls, denied calls, hook blocks, corrections (a later prompt that
   pushes back, a heuristic), interrupts, skills used and token usage when the store records it.
   Codex does not record denials or hook blocks, so for Codex those two come from the tool output
   text only and can be missed.

2. **Find repeated friction first.** The same failure, denial, hook block or correction in two or
   more sessions is the most valuable finding of the week. Then the one-off failures that cost the
   most.

3. **Open transcripts only where needed.** The digest prints each transcript's path. Grep it for
   the error text or the prompt and read around that spot; do not read a large transcript whole.

4. **Read the environment the findings touch:** the repo's `AGENTS.md`/`CLAUDE.md` and the global
   ones, `$NOTES_FOLDER/context/index.md`, `context/agents/*.md`, the change-workflow skills and
   hooks, and each repo's check command and CI. A check that exists but is not wired in is the
   finding, not a new check.

5. **Extract, group and rank.** Sort each finding into the sections of the template. Group by
   theme (one theme can hold a learning, a check and a memory line). Rank themes by
   **frequency × cost**: frequency is the number of sessions it showed up in; cost is high (wrong
   or unsafe output, a lost hour), medium (rework, many wasted calls) or low (awkward).

6. **Write the file** with the template below, then **present** it: the path, the top three themes
   in one line each, the worst session as a `retro-session` suggestion, and the question "Which of
   these should I apply?"

## Template

```markdown
---
created: <ISO 8601 UTC>
window: <2026-W49 | from..to>
agents: <claude, codex>
sessions: <count per agent>; skipped: <count>
type: retro-week
status: draft
---

# Retro: <window>

## Repeated friction
<The same failure or correction across sessions. One entry per theme, ranked.>

### 1. <theme> — <n> sessions — cost: high | medium | low
- **Seen in:** <agent id8, agent id8, ...>
- **What happens:** <one or two lines, paraphrased>
- **Proposal:** <file> — <the line to add, change or remove> (or: see Checks and hooks #n)

## Learnings
<What the week taught about the code, the tools or the way of working. Linked to sessions.>

## Skill updates
<A new skill, a change to one (file and section), or a no-op to remove. Linked to sessions.>

## Memory and steering updates
<Which line to add to or remove from which context/agents/<agent>.md, context/index.md,
AGENTS.md or CLAUDE.md. Linked to sessions.>

## Checks and hooks
<A new test, cop, CI job or hook, or an existing one to wire in or fix. Linked to sessions.>

## What worked
<Habits, skills and files that helped and should stay. Linked to sessions.>

## Deep dives
<Sessions worth a retro-session, with the reason.>

## Skipped sessions
<What the digest could not read, or none.>
```

## Pairs with

- `retro-session` — one session in depth, with the full list of categories (navigation, checks,
  coding standards, delegation, steering size, skills and hooks, tool economy, no-ops, information
  access).
- `handoff` — unfinished work goes in a handoff, not in a retro.
