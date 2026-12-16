# Migration prompt: from gem-written Claude Code agents to the plugin

Use this when a machine or a project was set up with `my-ruby-coding-agents`
0.9 or older. Those versions wrote the Claude Code agents as files and named
agents with underscores (`chief_of_staff`). Now the Claude Code agents come
from the `my-agents` plugin, and every agent has a hyphen name
(`chief-of-staff`).

Paste the prompt below into Claude Code or Codex, in the project you want to
migrate. The agent runs the steps and stops for your OK before it changes
anything. You can also follow the steps by hand; the README section
"Upgrading from 0.9" has the short form.

## The prompt

```text
Migrate this setup of my-ruby-coding-agents to the current version. Work
through the steps in order. Show me the output of every command. Stop and ask
me where a step says "ask".

Rules for the whole task:
- Run every command with --dry-run first when it has that option.
- Do not delete, move or edit a file yourself. Only the gem's commands change
  files, and only after I said yes to the dry run.
- Do not use --force.
- Do not edit files in my notes folder, CLAUDE.md, AGENTS.md or any settings
  file. Report what should change and let me do it.
- Do not push, commit or install anything outside these steps.
- If a command is missing or fails, stop and show me the error. Do not try
  another way.

Step 1. Check the gem.
- Run `my-ruby-coding-agents --version` and `my-ruby-coding-agents cleanup --help`.
- If `cleanup` is unknown, the gem is too old. Ask me to update it, then
  start again.

Step 2. Find what is installed. Tell me which of these exist:
- in this project: `.claude/agents/`, `.codex/agents/`,
  `.claude/hooks/my-ruby-coding-agents/`, `CLAUDE.md`, `AGENTS.md`;
- in my home folders: the same under `~/.claude` and `~/.codex`
  (or under CLAUDE_CONFIG_DIR and CODEX_HOME when they are set);
- whether NOTES_FOLDER is set, and whether `$NOTES_FOLDER/context/agents/`
  exists.
From this, tell me if I have a project install, a user install, or both.
Run the next steps once for each one: with the project directory for a
project install, with `--user` for a user install.

Step 3. Dry run of the cleanup.
- Run `my-ruby-coding-agents cleanup <dir or --user> --dry-run`.
- Explain the output in plain words:
  - `would remove`: a file the gem wrote and nobody edited.
  - `skip ... (edited; left in place)`: I changed this file. It stays.
  - `skip ... (not written by this gem; left in place)`: another tool or I
    wrote a file with the same name. It stays.
  - `skip ... (still used by a kept agent file; left in place)`: the hook
    script stays because an agent file I edited still needs it.
  - `would rename`: a memory file moves from an underscore name to a hyphen
    name. Its content does not change.
  - `skip ... already exists; merge the two files by hand`: both names
    exist. Show me both files and ask what to keep. Do not merge them.
  - `warning: <file>:<line> imports ...`: a line in my notes still names an
    old memory file. List each one with the new path to use.
- Ask me before you continue.

Step 4. Cleanup.
- After my yes, run the same command without --dry-run.
- Run it once more and confirm that it prints `Nothing to clean up`.
- For every file it skipped, tell me the file and why. An edited Claude Code
  agent file still loads under its short name, next to the plugin's agent.
  Ask me if I want to keep it. I delete it myself.

Step 5. Dry run of the install.
- Run `my-ruby-coding-agents install <dir or --user> --dry-run`.
- For Claude Code it must print two `would run claude plugin ...` lines and
  no agent file under `.claude/agents`.
- For Codex, a line `skip ... (edited; use --force to overwrite)` on an agent
  file means that file has no marker or was edited. If another tool wrote a
  file with the same name (for example `debugger.toml`), Codex will use that
  file and not this gem's agent. Report each such file. Do not overwrite it.
- Ask me before you continue.

Step 6. Install.
- After my yes, run the same command without --dry-run.
- If it prints `skip claude plugin (claude not found on PATH)`, show me the
  commands it lists. I run them later.
- If I had the old plugin named `chief-of-staff`, check `claude plugin list`.
  The marketplace renames it to `my-agents`. If both names are listed, or
  only the old one, tell me and stop. Do not uninstall a plugin yourself.

Step 7. Names in my own files.
- Agents have hyphen names now, and in Claude Code a plugin agent needs its
  full name: `my-agents:pr-reviewer`, not `pr-reviewer` or `pr_reviewer`.
  In Codex the name stays short: `pr-reviewer`.
- Search my own prompts, scripts and docs in this project for the old
  underscore names: api_cli_implementer, chief_of_staff, code_archaeologist,
  coherence_reviewer, contract_mapper, evidence_reviewer,
  pr_readiness_checker, pr_reviewer, quality_investigator, rails_explorer,
  rails_implementer, security_mapper, security_reviewer, test_designer,
  ui_implementer.
- Skip the folders the gem manages and anything under `vendor/`,
  `node_modules/` and `.git/`.
- List each hit with file and line, and the name to use. Do not edit them.

Step 8. Check the result.
- Run `my-ruby-coding-agents status <dir or --user>`. Every line must say
  `up to date` or `skipped`, or `edited` for a file I chose to keep, and
  there must be no note about leftover files.
  The command exits with 1 when a line says `edited`. For a file I chose
  to keep, that is expected.
- If NOTES_FOLDER is set, run `my-ruby-coding-agents notes`. It must print
  `Notes folder: OK`, or you list each problem it reports.
- For Codex with a project install: Codex loads the agents in
  `.codex/agents` only when it trusts the project. Tell me to check that
  this project is trusted in Codex.
- For Claude Code: tell me to start a new session and run
  `/my-agents:setup`. It prints one `ok` or `missing` line per item.

Step 9. Report. Give me a short list:
- what was removed, renamed and installed;
- every file that was skipped and what I should decide about it;
- every line in my notes or my own files that I should change;
- anything you could not check.
```

## What the prompt does not do

- It does not release or update the gem for you. The `cleanup` command must
  be in the installed version.
- It does not bring back the old memory check. The gem's old agent files
  denied every tool until the agent had read its memory. The plugin gives
  the memory to the agent when it starts and does not check a read. See
  "Agent memory" in the README.
- It does not edit your notes, your guide files or your own scripts. It
  reports what to change.
