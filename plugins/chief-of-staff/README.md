# Chief of staff plugin

The gem's agent team as a plugin, for people who do not want to install the gem.

- `agents/`: every agent that `my-ruby-coding-agents install` writes for Claude Code: `chief_of_staff`, the explorers and mappers, the implementers, `debugger`, the reviewers and `advisor`.
- `skills/chief-of-staff/SKILL.md`: the front door. It routes a request to one agent and covers the `chief_of_staff` jobs: main focus, week plan, log, update drafts, showcase and "what now". Drafts only; it never sends, posts, pushes or merges.

## Install

```sh
claude plugin marketplace add lucianghinda/my-ruby-coding-agents
claude plugin install chief-of-staff@my-ruby-coding-agents
```

In Claude Code the agents are named `chief-of-staff:<name>`, for example `chief-of-staff:rails_implementer` (`@agent-chief-of-staff:rails_implementer` to call one yourself), and the skill is `/chief-of-staff:chief-of-staff`.

## How the agent files are made

Do not edit `agents/*.md` by hand. They are generated from `templates/agents/*.md` by the gem's own renderer:

```sh
bundle exec rake plugin_agents
```

A test fails when a committed file differs from what the renderer produces. The rendering is what `install --claude` writes when `NOTES_FOLDER` is not set:

- **Models**: the defaults from `templates/models.yml`, per tier. To use other models, install with the gem and edit `models.yml`.
- **No memory line and no hooks.** The gem's memory line holds an absolute path to `$NOTES_FOLDER/context/agents/<name>.md` taken at install time, and its hooks run a script the gem writes into your hooks folder. A shared plugin has neither. Claude Code also ignores `hooks` in plugin agents. Agents still read `$NOTES_FOLDER` at run time where their instructions say so (`chief_of_staff`, `code_archaeologist`, the checklists).
- **No model routing sentence.** `{{model_routing}}` is only in the delegation guide (`templates/instructions.md`), which the gem writes into `AGENTS.md` and `CLAUDE.md`. The plugin writes no guide file; the skill holds the routing.

`pr_reviewer` still needs the gem: its runs are driven by `my-ruby-coding-agents review`.

## Plugin or gem: pick one

If you also ran `my-ruby-coding-agents install`, you have two copies of each agent. The plugin name is namespaced, so neither hides the other: in a test with Claude Code, a project with `.claude/agents/rails_implementer.md` and this plugin listed both `rails_implementer` and `chief-of-staff:rails_implementer`. The two copies can drift apart after an upgrade of one of them, and the lead may pick either. Use one way:

- the plugin, when you want the agents and the skill without Ruby;
- the gem, when you want agent memory, your own models, Codex agents or the delegation guide in `AGENTS.md` and `CLAUDE.md`.

## Codex

Codex plugins cannot ship agents. They carry skills, MCP servers, apps and hooks; custom agents load only from `~/.codex/agents/` and `.codex/agents/`. In Codex this plugin gives you the `chief-of-staff` skill only. Run `my-ruby-coding-agents install --codex` (or `--user`) for the agents.
