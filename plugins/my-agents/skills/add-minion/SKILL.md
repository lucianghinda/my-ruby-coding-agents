---
name: add-minion
description: Open one more Claude session in an open Herdr space, started with the agent the user names, or list the agents it can start with. Only the user starts it, with /my-agents:add-minion. NOT for a sub-agent inside this session, and NOT for opening a new space (scripts/new_space.rb).
argument-hint: "[list | <agent> [\"<space name>\"] [--skill NAME]]"
disable-model-invocation: true
---

# add-minion: one more session in an open space

The user typed: $ARGUMENTS

The script is `${CLAUDE_SKILL_DIR}/../../scripts/add_session.rb`. In Codex it is `scripts/add_session.rb` under the plugin root, the folder that holds `plugin.json`.

## List the agents

When the user typed `list` or nothing, run this and show its output as it is, then stop:

```sh
ruby "${CLAUDE_SKILL_DIR}/../../scripts/add_session.rb" --list-agents "<folder>"
```

`<folder>` is the folder in your `## This space` section, else the current project's folder.

## Open the session

1. The agent is the first word. Drop a `my-agents:` prefix.
2. The space is the name the user gave, else the one on the `Space:` line of your `## This space` section. When you have neither, ask the user for the space name; do not guess it.
3. Run it once, with `--skill NAME` when the user gave one. Quote each value for the shell:

   ```sh
   ruby "${CLAUDE_SKILL_DIR}/../../scripts/add_session.rb" --role "<agent>" "<space name>"
   ```

4. Tell the user the session name it prints. The new session sends `ready` to the lead of its space, not to you, unless you are the lead.

## When it fails

- `no agent named ...`: show the names it prints and ask which one. Do not pick one yourself.
- `Operation not permitted`: the sandbox blocks the Herdr socket. Ask for permission to run the same command outside the sandbox; do not change settings.
- Any other error: show it and stop. Do not open the tab another way.
