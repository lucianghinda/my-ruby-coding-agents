---
name: handoff-resume
description: Use when starting a session that should continue earlier unfinished work — "resume from the handoff", "pick up where we left off", "continue yesterday's work", "is there a handoff for this". Finds the latest unrestored handoff in $NOTES_FOLDER/handoffs/ (or the folder the request names), reads it, archives it and continues from its Next Steps. NOT for writing a handoff (handoff), NOT for an open decision's file (open-decision).
argument-hint: "[topic or file name] [folder, when not NOTES_FOLDER/handoffs]"
allowed-tools: [Read, Edit, Grep, Glob, AskUserQuestion, "Bash(git *)", "Bash(ls *)", "Bash(mv *)", "Bash(date *)"]
---

# handoff-resume — continue from a handoff

Read the handoff, check it still matches the code, then continue from Next Steps.

## Steps

1. **Find unrestored handoffs.**
   ```bash
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where notes go}
   DIR=$NOTES/handoffs   # or the folder the request names
   ls "$DIR"/*.md 2>/dev/null
   git rev-parse --show-toplevel; git branch --show-current
   ```
   Read each file's frontmatter and keep those with `restored: false`, newest `created` first.
   Prefer the ones whose `repo` matches this repository.
2. **Pick one.** One match: use it. Several: show a table (date, topic, repo, branch) and ask which.
   A topic or file name in the request picks it directly. None: list `$DIR/_archive/` and offer to
   reopen one; if that is empty too, say there is no handoff.
3. **Read it whole and summarize** in five lines: topic, repo and branch, created, goal, how many
   next steps and files to read.
4. **Check it against the code.** Run `git status` and `git log --oneline -5`. Say when the branch,
   the head or the modified files differ from the handoff; the code wins over the file.
5. **Mark and archive.** Set `restored: true` and add `restored_at: <ISO 8601 UTC>` in the
   frontmatter, then `mv` the file to `$DIR/_archive/`.
6. **Continue.** Read Files to Read first, note Failed Approaches so you do not repeat them, then
   start Next Steps item 1. Open Questions go to the user before the step that needs them.

## Pairs with

- `handoff` — writes the files this skill resumes from.
- `handoff-list` — see every handoff before picking one.
