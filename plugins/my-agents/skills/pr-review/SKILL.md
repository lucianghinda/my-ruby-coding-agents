---
name: pr-review
description: Local pull request review with the pr-reviewer agent and the plugin's own review script, no gem needed. Checks the problem statement, alignment, logical correctness, business rules (which rule the tests would let someone remove), expert guidance and safety; code decides the verdict. Use when the user asks to review their branch or a checked-out pull request with pr-reviewer, or to run review prepare, review next or review verdict. Nothing is posted. NOT for getting your own pull request ready to merge (readiness-to-merge) and NOT for judging someone else's open pull request (pr-readiness-checker).
---

# pr-review: a local pull request review without the gem

The review script is the gem's `my-ruby-coding-agents review` command, copied into this skill. It needs only `ruby` (3.4 or newer) and the standard library. In Claude Code run it as:

```sh
ruby "${CLAUDE_SKILL_DIR}/scripts/review.rb" <step>
```

In Codex and AGY CLI the script is [scripts/review.rb](./scripts/review.rb) (`skills/pr-review/scripts/review.rb` under the plugin root, the folder that holds `plugin.json`).

## Steps

1. From the repository root, write the bundle:
   - local commits: `ruby "${CLAUDE_SKILL_DIR}/scripts/review.rb" prepare` (add `--base REF` when origin's default branch is not the base);
   - a pull request: check it out first, then add `--pr N` (reads it with `gh`).
   It prints the bundle folder, the size, the safety paths hit and the guidance files found.
2. `ruby "${CLAUDE_SKILL_DIR}/scripts/review.rb" next <bundle>` prints one brief per check still due. Start one `my-agents:pr-reviewer` per brief, each with a fresh context; they can run in parallel. The script's output says `pr-reviewer`: in Claude Code pass the full name `my-agents:pr-reviewer` to the Agent tool, which rejects the short name of a plugin agent. Use the short name only in Codex, or when the plugin's agent is missing and the gem's copy exists.
3. Run `next` again until it says every check run has a result. Later `logical_correctness` runs are told what earlier runs found.
4. `ruby "${CLAUDE_SKILL_DIR}/scripts/review.rb" verdict <bundle>` writes `verdict.json` and `verdict.md` and exits 0 on approve, 1 otherwise. Show the verdict and the blocking findings.

Every output line that says "Next:" holds the exact command to run.

## Guidance files

For each checklist (`design-checklist.md`, `rails-risk-checklists.md`) `prepare` takes `$NOTES_FOLDER/context/` and the repository's `docs/` as of the base commit. Only when neither has that checklist does it use the plugin's copy in `checklists/`. Settings come from `.pr-review.yml` as of the base commit.

## Rules

- Never post, comment, approve or merge on GitHub because of this skill.
- If `ruby` is missing or too old, say so, point to `/my-agents:setup`, and stop.
- Do not edit the bundle by hand, except the result files the `my-agents:pr-reviewer` runs write.
