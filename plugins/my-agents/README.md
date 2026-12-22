# my-agents plugin

The agent team for Claude Code. `my-ruby-coding-agents install` installs this plugin; it also works without the gem.

This plugin was named `chief-of-staff` before. The marketplace's `renames` map moves an installed `chief-of-staff` to `my-agents`; the agents and skills then carry the `my-agents:` prefix.

## Install everything

```sh
claude plugin marketplace add lucianghinda/my-ruby-coding-agents
claude plugin install my-agents@my-ruby-coding-agents
```

The plugin declares `change-workflow` (codebase-research, open-decision, change-spec, handoff, retros) in `dependencies`, so this one install brings both, and Claude Code installs it again if it goes missing. Codex does not read that field: there, install `change-workflow` yourself.

Then run `/my-agents:setup` in Claude Code. It checks Ruby, the review script, the checklists and `change-workflow`, prints `ok` or `missing` per item with the command that fixes it, and installs nothing.

## What is in it

- `agents/`: every bundled agent: `my-agents:chief-of-staff`, the explorers and mappers, the implementers, `my-agents:principal-dev`, `my-agents:debugger`, `my-agents:chief-orchestrator`, the reviewers and `my-agents:advisor`.
- `skills/route/`: the front door (named `chief-of-staff` before 0.3.0; the agent keeps that name). It only routes: it picks one agent for a request, and it sends the week's jobs to `my-agents:chief-of-staff`: main focus, week plan, log, update drafts, showcase and "what now". Drafts only; it never sends, posts, pushes or merges.
- `skills/pr-review/`: a local pull request review with `my-agents:pr-reviewer`. Its `scripts/review.rb` is the gem's `review` command (`prepare`, `next`, `verdict`) as a plain Ruby script: Ruby 3.4 or newer and the standard library, no gem.
- `skills/setup/`: the check above.
- `skills/add-minion/`: adds a session with the agent you name to an open space, or lists the agents. Only you start it. See Add a session to an open space below.
- `hooks/hooks.json` and `scripts/memory.rb`: give each agent its memory from the notes folder when it starts. See Agent memory below. `scripts/agent_memory.rb` holds the lookup; `memory.rb` and `agent_body.rb` both require it.
- `change-workflow`: not in this folder; a separate plugin in the same marketplace that this one depends on.
- `checklists/`: `design-checklist.md` and `rails-risk-checklists.md`. The agents look for each one in `$NOTES_FOLDER/context/`, then in the project's `docs/`, then here. `review.rb prepare` reads the notes folder and the project's `docs/` (as of the base commit) and uses the plugin's copy only for a checklist neither has.
- `scripts/agent_body.rb`: prints one agent's instructions, with its memory and the shared rules as text when asked, for a script that starts a session with them. See Start a session as one agent below.
- `scripts/new_space.rb`: opens a space in the Herdr desktop app with a `chief-orchestrator` lead and its minion sessions, each told the names of the others. See Start a project space below.

In Claude Code the agents are named `my-agents:<name>`, for example `my-agents:rails-implementer` (`@agent-my-agents:rails-implementer` to call one yourself), and the skills are `/my-agents:route`, `/my-agents:pr-review`, `/my-agents:setup` and `/my-agents:add-minion`. Claude Code rejects the short name of a plugin agent (`rails-implementer`), so a prompt, a skill or a script that starts one must use the full name.

`my-agents:rails-implementer` does not need `change-workflow` to work. It uses the two checklists when it finds them, and a `change-spec` brief when you give it one.

## Agent memory

A plugin agent reads its memory from the notes folder at run time: `$NOTES_FOLDER/context/agents/<name>.md`, for example `context/agents/rails-implementer.md` for `my-agents:rails-implementer`. It is the same file the gem's memory line names for a Codex agent, so one notes folder serves both tools. The file is optional and extends the agent's instructions with your local rules. `my-ruby-coding-agents notes --init` creates the folder.

How it gets there:

- `hooks/hooks.json` has one `SubagentStart` hook with the matcher `^my-agents:`, so it runs only for this plugin's agents. It runs `scripts/memory.rb` with the `ruby` on your `PATH` (standard library only, Ruby 2.6 or newer).
- The script takes the agent name from the hook input, and reads `NOTES_FOLDER` from the environment each time, so moving the folder needs no reinstall.
- When the memory fits, the agent gets its text after the line "Your memory is below: the full text of `<path>`. It extends your instructions; follow it. Do not read that file again." Claude Code passes at most 10,000 characters of a hook's context to an agent, so the script sends the text only when the whole context is at most 9,000 bytes.
- What the hook cannot give as text, it gives as a list of absolute paths, before the memory text. The list starts with: "Before you start the task, read each of these files fully with the Read tool, even when the task is small or says to do nothing else. They are part of your instructions; reading them is part of starting up, not part of the task." Each line of the list is one file and why it is there: "your memory, too long to include here" (or "not included here because it is not UTF-8 text"), "imported by your memory", "the rules shared by all agents", "imported by the shared rules".
- `@path` imports in a memory file are not expanded. The script finds them the way Claude Code reads them (at a line start or after a space, outside code, relative to the importing file, absolute or with `~`, at most four imports deep) and puts each imported file in the list. An import that is not a readable file is left out; `my-ruby-coding-agents notes` reports those.
- Every agent's text also starts with one line that names its memory file by `$NOTES_FOLDER`, for the case where no hook ran. An agent without the Bash tool cannot resolve `$NOTES_FOLDER`; it then goes on without its memory.
- Without the file, the agent gets one line: "You have no memory file yet (it would be `<path>`). Do not look for one now." That saves the lookup the line above asks for, and "yet" is meant: add the file at that path and the agent gets it the next time it starts. Without `NOTES_FOLDER` the line names the file as `$NOTES_FOLDER/context/agents/<name>.md` and says the variable is not set. An empty or unreadable file gives "Your memory file `<path>` is empty. Continue without it." (or "cannot be read"). The hook never writes a memory file, and the agent is not told to: you write it, or a retro skill does with your OK.
- When `$NOTES_FOLDER/context/index.md` exists and is not empty, it is in the list as "the rules shared by all agents", with the files it imports, for an agent with or without a memory file of its own. It is the path, not the text, so the shared rules do not use the 9,000 bytes; the agent spends one Read on each file.
- The hook never stops an agent: it always exits 0, and on bad input or any error it prints nothing. The name must be a plain agent name (lowercase letters, digits, hyphens), so it cannot point outside `context/agents/`.

What the plugin does not do: it does not check that the agent read the files in the list, and its hook reaches sub-agents only. Gem versions up to 0.9 wrote Claude Code agent files with hooks that denied other tools until the agent had read its memory; the gem no longer writes them. A main session gets the shared `context/index.md` through the import the gem writes into `CLAUDE.md`. The plugin cannot force these reads, so keep a rule that must never be missed in the memory file itself, where it arrives as text.

The hook is written for Claude Code. In Codex the plugin ships no agents, so no agent type starts with `my-agents:` and the script prints nothing. Whether Codex lists this hook for review was not checked.

## How the generated files are made

Do not edit `agents/*.md`, `skills/pr-review/scripts/` or `checklists/` by hand. They are generated by the gem's own code:

```sh
bundle exec rake plugin_agents
```

A test fails when a committed file differs from what the generator produces.

- **Agents** come from `templates/agents/*.md`:
  - **Models**: the defaults from `templates/models.yml`, per tier.
  - **The plugin's own memory line and no hooks in the agent files.** A shared plugin cannot hold an absolute path to your notes folder, and Claude Code ignores `hooks` in plugin agents. The generator puts a line with `$NOTES_FOLDER` in it first in each agent, and the plugin's own hook gives the agent its memory (see Agent memory). Agents also read `$NOTES_FOLDER` at run time where their instructions say so (`my-agents:chief-of-staff`, `my-agents:code-archaeologist`, the checklists).
  - **No model routing sentence.** `{{model_routing}}` is only in the delegation guide (`templates/instructions.md`), which the gem writes into `AGENTS.md` and `CLAUDE.md`. The plugin writes no guide file; the skill holds the routing.
  - **The plugin's own words for three placeholders.** `{{review}}` becomes the plugin's review script instead of `my-ruby-coding-agents review`, and `{{design_checklist}}` and `{{rails_risk_checklist}}` add the plugin's copy as the last place to look. Claude Code replaces `${CLAUDE_PLUGIN_ROOT}` in a plugin agent's text with the plugin folder.
  - **Full names for other agents.** Where an agent's text names another agent in backticks, the generator puts `my-agents:` before the name: the plugin's `debugger` hands a fix to `my-agents:rails-implementer`. The files the gem installs keep the short name.
- **The review script** is a copy of `lib/my_ruby_coding_agents/review/*.rb` plus a small `review.rb` that checks the Ruby version and loads them.
- **The checklists** are copies of `docs/design-checklist.md` and `docs/rails-risk-checklists.md`.

## Plugin and gem

The gem and this plugin work together. `my-ruby-coding-agents install` installs this plugin and writes no Claude Code agent files. The plugin has the agents, the skills and the memory hook. The gem adds:

- the delegation guide in `CLAUDE.md` and `AGENTS.md`;
- the shared `context/index.md` import for the main session;
- the Codex agents;
- the notes folder checks.

Gem versions up to 0.9 wrote `.claude/agents/*.md`. While those files are in place you have two copies of each agent. The plugin name is namespaced, so neither hides the other: in a test with Claude Code, a project with `.claude/agents/rails-implementer.md` and this plugin listed both `rails-implementer` and `my-agents:rails-implementer`. The two copies can drift apart, and the lead may pick either. Remove the old files with `my-ruby-coding-agents cleanup` (run it with `--dry-run` first).

## Start a session as one agent

A launcher script can start a main session that works as one of the agents, for example one terminal tab per agent. A script cannot read the agent from `.claude/agents/`, because the plugin writes no file there. `scripts/agent_body.rb` prints the agent's instructions instead:

```sh
ruby scripts/agent_body.rb chief-of-staff                # the text after the frontmatter
ruby scripts/agent_body.rb --with-memory chief-of-staff  # the same, then the agent's memory and the shared rules
ruby scripts/agent_body.rb my-agents:chief-of-staff      # the full name works too
ruby scripts/agent_body.rb --list                        # the agent names, one per line
```

An unknown name prints the names on stderr and exits 1. The script needs only the standard library and runs on Ruby 2.6 or newer. It replaces `${CLAUDE_PLUGIN_ROOT}` in the text with the plugin's folder, since Claude Code does that only for an agent it loads from the plugin, and it leaves out the generator's marker line.

The installed plugin sits in a folder whose path has the version in it (`~/.claude/plugins/cache/<marketplace>/my-agents/<version>/`), so do not write that path into a script. Ask Claude Code where the plugin is: `claude plugin list --json` gives each installed plugin's `installPath`.

```sh
root=$(claude plugin list --json | ruby -rjson -e '
  plugin = JSON.parse($stdin.read).find { |p| p["id"] == "my-agents@my-ruby-coding-agents" && p["enabled"] }
  puts plugin["installPath"] if plugin')
[ -n "$root" ] || { echo "the my-agents plugin is not installed" >&2; exit 1; }

claude -n chief-of-staff --append-system-prompt "$(ruby "$root/scripts/agent_body.rb" --with-memory chief-of-staff)"
```

The `id` is `<plugin>@<marketplace>`; change it when you added the marketplace under another name. With a checkout of this repository loaded through `--plugin-dir`, use `plugins/my-agents` in the checkout as the root, and load `plugins/change-workflow` with a second `--plugin-dir` (or pass the `plugins` folder): in our runs Claude Code 2.1.346 did not load `my-agents` without the plugin it depends on, and printed no error.

The plugin's hook gives memory to sub-agents only, and a session started this way is a main session. `--with-memory` closes that gap: after the agent's text the script prints the files the hook would give, found by the same code (`scripts/agent_memory.rb`), with the same rule for the name, the same import rules and the same limit of four imports deep. The hook gives some of these files as a path to read. The script gives every one as text, because in test runs a main session often skipped a file it was only told to read. There is no size limit, because the text goes into a system prompt and not through a hook.

- The memory: "Your memory is below: the full text of `<path>`. It extends your instructions; follow it. Do not read that file again." and the whole text of `$NOTES_FOLDER/context/agents/<name>.md`.
- Without `NOTES_FOLDER` or without the file: the line "You have no memory file yet (it would be `<path>`). Do not look for one now." The script still exits 0, so a launcher needs no special case.
- Each file the memory imports with an `@path` line, and each file those import: "The full text of `<absolute path>` (imported by your memory) is below. [...]" and the whole text.
- The shared rules, when `$NOTES_FOLDER/context/index.md` exists, with or without a memory file: the whole text under its absolute path, then each file it imports, the same way.
- A file is in the text once, also when the memory and the shared rules both import it or when two paths lead to it.
- A file that is missing, cannot be read, is empty or is not UTF-8 text is not included. One line names it: "`<path>` (imported by your memory) is not included here: it is missing or cannot be read. Continue without it."

When any of these files is included, the text says once that the files `@path` lines name are already there, down to four imports deep, so the session does not read them. A file imported deeper than that is not in the text. If your `CLAUDE.md` already imports `context/index.md` (the gem's `install` writes the import), the session gets the shared rules twice.

All of this is fixed at launch: the script reads the memory, the shared rules and the imported files once, when the launcher runs it. Change one of them and the running session does not see it; start the session again. A sub-agent is different: the hook reads the files each time the agent starts.

A session started this way gets the agent's text, but not the frontmatter: the model, the effort and the tool list in it do not apply. In its text the other agents keep their full names (`my-agents:rails-implementer`), so the plugin must be enabled for the session to start them.

## Start a project space

`scripts/new_space.rb` opens a space in the [Herdr desktop app](https://herdr.dev/download/) with one tab per Claude session: a lead that runs `chief-orchestrator`, and its minions (two `principal-dev` by default). Each session knows the names of the others, so they talk with Claude Code's own session messaging (`SendMessage`, `ListAgents`).

```sh
new_space.rb [--project NAME] [--cwd DIR] [--minions N] [--dry-run] "<space name>"
```

| Tab | Session name (`claude -n`) | Role |
|---|---|---|
| `orchestrator` | `<slug>_orchestrator` | `chief-orchestrator` |
| `minion-<n>` | `<slug>_minion_<n>` | `principal-dev` |
| `<role>` | `<slug>_<role>` | another role from the brief: `pr-reviewer` gives the tab `pr-reviewer` and the session `<slug>_pr_reviewer` (`pr-reviewer-2` for a second one) |

`<slug>` is the space name in snake case: `"Choose Ruby"` gives `choose_ruby_orchestrator`.

Each session starts as `claude -n <name>` in a login shell, so your shell profile (`NOTES_FOLDER`, keys, the Ruby manager) loads as in a new terminal. A question from the profile stops the tab before claude starts; the script sets `DISABLE_AUTO_UPDATE=true` so oh-my-zsh does not ask about an update, and any other question you answer in the tab. It gets:

- the role's text with its memory, from `agent_body.rb --with-memory` (see Start a session as one agent). A role this plugin does not have comes from `.claude/agents/<role>.md` in the folder or in your home, without memory. A role found in neither starts with the next part only, and the script prints a warning.
- a `## This space` section: the space, the project, its own name and role, its lead, every session name with its role, the files to read, the files the lead keeps, and the brief's text, or the path where the script looked for a brief and found none. A minion is also told that a task from its lead is not your OK to push, merge, deploy or post. It tells the session to talk only to these names, since `ListAgents` also lists the sessions of other spaces, and never to type into another session's terminal: text that a session or a tool pastes into a tab is not your OK. This is a rule in the prompt, not a lock; to enforce it, deny `hc send` and `hc keys` in your Claude Code permissions.
- a first message: a minion reads its files and sends the lead `ready`. The lead reads its files, waits for those lines, then tells you the goal as it understands it and the first tasks it plans, and waits for your OK before it hands out work. The message is claude's own prompt argument. Herdr's `task` argument would go to the login shell instead, since Herdr adds it to the end of the command.

### The project brief

`--project NAME` reads `$NOTES_FOLDER/projects/NAME/project.md`. Every key is optional:

```markdown
---
folder: ~/work/my-app             # where every tab starts
read:                             # relative to NOTES_FOLDER, or absolute
  - projects/my-app/decisions.md
maintain:                         # the lead keeps these up to date
  - projects/my-app/status.md
minions:                          # default: two principal-dev
  - { role: principal-dev }
  - { role: pr-reviewer }
---
What the project is, the current goal, rules for it.
```

When the file is missing, the script prints its path and this template, and exits 2; it never writes the brief.

Without `--project`, the script looks for a brief under the space's name: `"Choose Ruby"` finds `projects/choose_ruby/project.md` or `projects/choose-ruby/project.md`. When there is one, the space uses it as if you had named it. When there is none, the space still starts: every session gets the session names and one line with the path the script looked for, and the lead asks you for the goal. A brief that is found but not valid stops the script with exit 2.

The folder is `--cwd`, then the brief's `folder`, then `$DEFAULT_WORK_FOLDER`. `--minions N` (1 to 6) starts N `principal-dev` minions in place of the brief's list. `--dry-run` prints each session's command, its full added prompt and its first message, and starts nothing.

### Add a session to an open space

`scripts/add_session.rb` adds one more session to a space that is already open. The lead runs it: its `## This space` section has the command with the script path.

```sh
add_session.rb [--role AGENT] [--skill NAME] [--dry-run] "<space name>"
add_session.rb --list-agents [DIR]
```

You can run it yourself from any Claude Code session:

```text
/my-agents:add-minion list
/my-agents:add-minion pr-reviewer
/my-agents:add-minion rails-explorer "Choose Ruby"
```

Without a space name it uses the space the session is in.

`--list-agents` prints each agent you can name, with what it is for: the plugin's, then those in `.claude/agents` of `DIR` (default: the current folder), then those in `~/.claude/agents`. When two have the same name, the first one in that order is used. Agents of other plugins are not listed and cannot be used. The lead has this command too. A `--role` that no agent has is refused with exit 2.

The script finds the open space by its name, opens one more tab and starts a named `claude` session in the folder of the space. The tab and the session are named after the role: `--role pr-reviewer` gives the tab `pr-reviewer` and the session `<slug>_pr_reviewer`, and a second one gives `pr-reviewer-2` and `<slug>_pr_reviewer_2`. The default role keeps the minion numbers: `minion-3` after `minion-2`, and the number after the highest when a tab was closed. The new session gets the text and memory of `--role` (default `principal-dev`), the `## This space` section, and a first message: read its files, load the skill of `--skill` when you gave one, then send the lead `ready, I am <name>, role <role>`. The script prints the new session name, so the lead knows it before the `ready` line arrives.

The sessions that were already in the space get no message about the new one; the lead does, and it hands out the work. Each session is told that the live list of sessions is the current one: every name that starts with `<slug>_` is in the space, and all of them but the lead are its minions, whatever their role. So do not give a space a name that starts with the name of another open space (`Choose` and `Choose Ruby`): the sessions of the second would count for the first too. A session that was there before shows in the new one with the role `minion`, because Herdr knows the tabs and not their roles. The script refuses a space that is not open, and a space that already has six tabs besides the lead's, both with exit 1. Every such tab counts, also one you opened yourself, and each shows in the new session's list. `chief-orchestrator` adds a session only when the plan you approved names it or you ask for it, since each session costs you money.

### Running it

The script finds the app through `$HERDR_APP`, then `herdr-app` on your `PATH`, then `/Applications/Herdr.app`, and needs the Herdr window open. It refuses a space name that already exists. In a folder Claude Code does not trust yet, every tab first stops at Claude Code's trust question; answer it in each tab, or start the space in a folder you already opened with Claude Code. Closing a space in Herdr ends its sessions.

The installed plugin sits in a folder whose path has the version in it, so call the script through a shell function that asks Claude Code where the plugin is on each run:

```sh
new-space-with-minions() {
  local root
  root=$(claude plugin list --json | ruby -rjson -e '
    plugin = JSON.parse($stdin.read).find { |p| p["id"] == "my-agents@my-ruby-coding-agents" && p["enabled"] }
    puts plugin["installPath"] if plugin')
  [ -n "$root" ] || { echo "the my-agents plugin is not installed" >&2; return 1; }
  ruby "$root/scripts/new_space.rb" "$@"
}
```

The prompts are fixed at launch, like any session started from `agent_body.rb`: change the brief or a memory file and start the space again.

## Codex

Codex plugins cannot ship agents. They carry skills, MCP servers, apps and hooks; custom agents load only from `~/.codex/agents/` and `.codex/agents/`. In Codex this plugin gives you the skills only. Run `my-ruby-coding-agents install --codex` (or `--user`) for the agents.
