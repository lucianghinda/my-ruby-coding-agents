---
name: handoff-list
description: Use when the user wants to see which handoffs exist — "list my handoffs", "what handoffs are there", "anything left from last session". Lists active (unrestored) and archived handoffs in $NOTES_FOLDER/handoffs/ (or the folder the request names) with date, topic, repo, branch and status. Read-only. NOT for resuming one (handoff-resume), NOT for open decisions (open-decision).
argument-hint: "[folder, when not NOTES_FOLDER/handoffs]"
allowed-tools: [Read, Grep, Glob, "Bash(ls *)"]
---

# handoff-list — show the handoffs

1. **Scan.**
   ```bash
   NOTES=${NOTES_FOLDER:?NOTES_FOLDER is not set: ask the user where notes go}
   DIR=$NOTES/handoffs   # or the folder the request names
   ls "$DIR"/*.md "$DIR"/_archive/*.md 2>/dev/null
   ```
2. **Read each file's frontmatter:** `created`, `topic`, `repo`, `branch`, `trigger`, `restored`,
   `restored_at`.
3. **Show two tables, newest first.** Active: date, topic, repo, branch. Archived: the same plus
   restored at. With no files, say there are none and that `handoff` writes one.
4. When active handoffs exist, offer `handoff-resume` in one line. Change no file.
