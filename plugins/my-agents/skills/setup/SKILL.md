---
name: setup
description: Check that the my-agents plugin has what it needs and print one ok or missing line per item with the exact fix command. Installs nothing. Use when the user types /my-agents:setup, or asks whether the my-agents plugin, its review script or its checklists are set up, or why pr-review cannot run. NOT for installing or configuring other tools, and NOT for setting up a project or a notes folder.
---

# setup: check the my-agents plugin, install nothing

Run the check and show its output as it is:

```sh
ruby "${CLAUDE_SKILL_DIR}/scripts/check.rb"
```

In Codex and AGY CLI the script is [scripts/check.rb](./scripts/check.rb) (`skills/setup/scripts/check.rb` under the plugin root, the folder that holds `plugin.json`).

If `ruby` is not found, do not run anything else. Print:

```text
missing  ruby 3.4+                    ruby is not on PATH
         fix: install Ruby 3.4 or newer (for example `brew install ruby`, or your version manager)
```

## What it checks

One line per item, `ok` or `missing` (`unknown` when it cannot tell), and under each missing item the command that fixes it:

- **Ruby**: present, and its version. The review script needs 3.4 or newer.
- **Review script**: `skills/pr-review/scripts/review.rb --help` runs.
- **Checklists**: where each one comes from, in the order the agents look: `$NOTES_FOLDER/context/`, the project's `docs/`, the plugin's `checklists/`.
- **change-workflow plugin**: a dependency of my-agents, so installing my-agents installs and enables it. Missing or disabled means it was removed or turned off; the line shows the command that brings it back.

The script exits 1 when an item is missing. An `unknown` line (for example no `claude` command, as in Codex) does not fail the check.

## Rules

- Never run a fix command yourself. Show it; the user decides.
- Do not change settings, files or plugins.
