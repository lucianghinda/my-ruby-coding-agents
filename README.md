# my-ruby-coding-agents

Set up a shared set of Ruby and Rails coding agents for Codex and Claude Code.
The gem keeps each agent's instructions in one Markdown template. For Codex it
writes the agent files into the project. For Claude Code it installs the
`my-agents` plugin, which ships the same agents.

The installer also adds a short delegation guide to `AGENTS.md` and
`CLAUDE.md`. It uses marker comments so later runs update the guide instead of
adding duplicates.

## Installation

Requires Ruby 4.0 or newer.

```sh
gem install my-ruby-coding-agents
```

Or add it to a bundle:

```sh
bundle add my-ruby-coding-agents
```

## Usage

Set up Codex and Claude Code in the current directory:

```sh
my-ruby-coding-agents install
```

Pass a project directory, choose one target, or preview the changes:

```sh
my-ruby-coding-agents install ./my-app --codex
my-ruby-coding-agents install ./my-app --claude
my-ruby-coding-agents install ./my-app --dry-run
```

The directory defaults to `.`. `--codex` and `--claude` limit the run to one
tool; with neither flag, `install` does both. What it does differs per tool:

| Tool | Agent files | Delegation guide | Plugin |
| --- | --- | --- | --- |
| Codex | writes `.codex/agents/*.toml`, one per agent | block in `AGENTS.md`, short agent names (`rails-implementer`) | none, unless you pass `--advisor`, `--skills` or `--pr-watch` |
| Claude Code | writes none | block in `CLAUDE.md`, plugin agent names (`my-agents:rails-implementer`) | installs `my-agents`, which ships the agents |

For Claude Code, `install` runs these two commands after the file writes:

```sh
claude plugin marketplace add lucianghinda/my-ruby-coding-agents
claude plugin install my-agents@my-ruby-coding-agents --scope project
```

- `--no-plugin` skips them. `install` then writes only the `CLAUDE.md` block.
  Use it when the plugin is already installed, or when you install it yourself.
- `--dry-run` prints them with `would run` and runs nothing.
- When the `claude` program is not on `PATH`, `install` prints
  `skip claude plugin (claude not found on PATH)` and exits 0. The `CLAUDE.md`
  block is written, but no agents are installed. `install` then prints the
  commands it did not run; run them, or `install` again, once Claude Code is
  there.
- When a command fails, `install` prints its output and `failed: <command>`,
  and exits 1.

Claude Code names a plugin's agent `<plugin>:<agent>` and does not accept the
short name. So the `CLAUDE.md` block names every agent in full
(`my-agents:debugger`), and the `AGENTS.md` block keeps the short names Codex
uses.

Codex loads the agents in a project's `.codex/agents` only when it trusts that
project. In an untrusted project it does not find them.

For a repository that must not get these files, such as an employer's,
install into your home folders instead. Codex agents go to `~/.codex/agents/`,
the delegation section to `~/.codex/AGENTS.md` and `~/.claude/CLAUDE.md`, and
plugins install with Claude Code's user scope (`--scope user`).
`CODEX_HOME` and `CLAUDE_CONFIG_DIR` move those folders, as they do for the
tools. The agents then load in every project on that machine.

```sh
my-ruby-coding-agents install --user
my-ruby-coding-agents status --user
```

### AGY CLI

`--agy` sets up Google's Antigravity CLI (`agy`). It is not part of the
default run, so name every tool you want:

```sh
my-ruby-coding-agents install ./my-app --agy
my-ruby-coding-agents install ./my-app --codex --claude --agy
```

It writes one agent file per agent to `.agents/agents/*.md` and the block in
`AGENTS.md`, with short agent names. With `--user` the files go to
`~/.gemini/config`; `AGY_CONFIG_DIR` moves that folder. `status`, `notes` and
`cleanup` take `--agy` too.

AGY gives custom agents no search tool, so the read-only agents (`advisor`,
`rails-explorer`, `security-mapper` and others) get its shell, with the
instruction to use it only for searching and reading. AGY does not enforce
that; use its permission settings if you need a hard limit.

`--advisor`, `--skills` and `--pr-watch` install each plugin from its folder
in this repository, since AGY does not know the repository as a marketplace:

```sh
agy plugin install https://github.com/lucianghinda/my-ruby-coding-agents/tree/main/plugins/advisor
```

### Upgrading from 0.9

Version 0.9 and older wrote the Claude Code agents as files
(`.claude/agents/*.md`) and a hook script
(`.claude/hooks/my-ruby-coding-agents/memory_check.rb`). `install` no longer
writes them and never removes them. Until you remove them, Claude Code lists
each agent twice: `rails-implementer` from the old file and
`my-agents:rails-implementer` from the plugin.

1. Update the gem: `gem update my-ruby-coding-agents`.
2. See what would go: `my-ruby-coding-agents cleanup ./my-app --dry-run`.
3. Remove the old files: `my-ruby-coding-agents cleanup ./my-app`.
4. Install: `my-ruby-coding-agents install ./my-app`.

Use `--user` in place of the directory when you installed into your home
folders. `cleanup` keeps every file you edited; see
[Cleaning up files from older versions](#cleaning-up-files-from-older-versions).
While old files are still in place, `install` and `status` print one note
that tells you to run `cleanup`.

To let an agent do these steps on another machine, paste the prompt in
[docs/migration-prompt.md](docs/migration-prompt.md) into Claude Code or
Codex. It runs each command with `--dry-run` first and asks before it
changes anything.

What changes for Claude Code:

- The old agent files had hooks that denied every other tool until the agent
  had read its memory file. These hooks are gone. The plugin gives each agent
  its memory when the agent starts, and does not check that the agent read a
  file it only got as a path (see [Agent memory](#agent-memory)).
- The agents use the models from `templates/models.yml` as shipped in the
  plugin. A change to that file no longer reaches the Claude Code agents.
- A prompt or a script that names an agent by its short name must use the
  full name, for example `my-agents:pr-reviewer`.

### Refreshing after a gem upgrade

Each generated Codex agent file has a marker line with a hash of its content:
a `# my-ruby-coding-agents: <hash>` comment on the first line. Codex ignores
this comment. The installer uses the hash to tell a file nobody edited from an
edited one.

Running `install` again applies these rules to each Codex agent file:

| File state | Action |
| --- | --- |
| Missing | `write` |
| Generated, not edited, same as the gem | `skip ... (up to date)` |
| Generated, not edited, gem has a newer version | `update` |
| Edited by hand, or no marker | `skip ... (edited; use --force to overwrite)` |

So after a gem upgrade, a plain `install` refreshes every Codex agent file you
did not edit and keeps your edits. Use `--force` to overwrite all Codex agent
files, including edited ones:

```sh
my-ruby-coding-agents install ./my-app --force
```

Agent files installed by a version without markers count as edited. Run
`install --force` once to replace them with marked files.

`--dry-run` prints the same lines with a `would ` prefix (`would write`,
`would update`, `would overwrite`) and writes nothing.

The delegation section in `AGENTS.md` and `CLAUDE.md` sits between marker
comments. `install` adds it when missing and replaces only that block when it
is out of date; the rest of the file stays as is.

The Claude Code agents are in the plugin, so a gem upgrade does not change
them. Update the plugin with Claude Code's own plugin commands.

### Cleaning up files from older versions

`cleanup` removes files that older versions wrote and this version no longer
uses. `install` never removes them. Run it with `--dry-run` first:

```sh
my-ruby-coding-agents cleanup ./my-app --dry-run
my-ruby-coding-agents cleanup ./my-app
my-ruby-coding-agents cleanup --user
```

```text
remove .codex/agents/chief_of_staff.toml
remove .claude/agents/chief-of-staff.md
remove .claude/agents/chief_of_staff.md
skip .claude/agents/pr-reviewer.md (edited; left in place)
remove .claude/hooks/my-ruby-coding-agents/memory_check.rb
remove .claude/hooks/my-ruby-coding-agents/ (empty folder)
removed 4, renamed 0, skipped 1
```

It looks in the same folders `install` uses, for these files only:

| Tool | Files |
| --- | --- |
| Codex | agent files under the 15 old underscore names (`chief_of_staff.toml`). The current files (`chief-of-staff.toml`) stay: `install` still writes them. |
| Claude Code | every agent file the gem wrote: the 15 old underscore names and the 19 current names (`chief-of-staff.md`), since the agents now come from the `my-agents` plugin. Also the hook script `hooks/my-ruby-coding-agents/memory_check.rb`, and its folder when the script was the only file in it. |

`--codex`, `--claude` and `--user` select the tool and the folders as they do
for `install`. The same rule applies to every file:

| File | Action |
| --- | --- |
| Generated, not edited | `remove` |
| Generated, then edited by hand | `skip ... (edited; left in place)` |
| No marker (you or another tool wrote it) | `skip ... (not written by this gem; left in place)` |
| A symlink | `skip ... (symlink; left in place)` |

The hook script has one more rule. The old agent files run it from their
hooks. While `cleanup` keeps a Claude Code agent file that names the script
(an edited file or one without the marker), or keeps one that is a symlink,
the script and its folder stay:

```text
skip .claude/agents/pr-reviewer.md (edited; left in place)
skip .claude/hooks/my-ruby-coding-agents/memory_check.rb (still used by a kept agent file; left in place)
```

Delete the kept agent file, or take the `hooks:` block out of it, and run
`cleanup` again to remove the script.

`cleanup` never touches the current Codex agent files, settings files,
`AGENTS.md` or `CLAUDE.md`, or an agent file under a name the gem never used,
and it has no `--force`. Delete a skipped file by hand when you no longer need
it. A Claude Code agent file you keep still loads under its short name, next
to the plugin's agent.

When `NOTES_FOLDER` is set, `cleanup` also checks the
[agent memory](#agent-memory) files, which no agent reads under an old name:

- `context/agents/chief_of_staff.md` is renamed to `chief-of-staff.md`. The
  content does not change.
- When both files exist, or the old one is a symlink, it is skipped and
  nothing changes. Merge the two files by hand.
- An `@path` import that still names an old memory file, in
  `context/agents/*.md` or `context/index.md`, is reported with its file and
  line, and with the path to use instead when a file with the new name
  exists. `cleanup` does not edit your notes; change the line yourself.

Without `NOTES_FOLDER` it prints a note that memory files were not checked.

`--dry-run` prints the same lines with a `would ` prefix (`would remove`,
`would rename`) and changes nothing. `cleanup` exits with 0, also when it
skipped files. A second run prints `Nothing to clean up`, followed by
`(skipped N)` when files it keeps are still there.

### Checking a project

`status` prints one line per file that `install` would manage, with its state:

```sh
my-ruby-coding-agents status ./my-app
my-ruby-coding-agents status ./my-app --codex
```

```text
up to date    .codex/agents/rails-explorer.toml
outdated      .codex/agents/test-designer.toml
edited        .codex/agents/debugger.toml
missing       .codex/agents/ui-implementer.toml
up to date    AGENTS.md
missing block CLAUDE.md
```

Codex agent files are `missing`, `up to date`, `outdated` (not edited, but
the gem has a newer version), or `edited` (edited by hand or without a
marker). `AGENTS.md` and `CLAUDE.md` are `missing block`, `up to date`, or
`outdated`. `status` exits with 0 when everything is up to date and 1
otherwise, so you can use it in CI.

For Claude Code, `status` checks only the `CLAUDE.md` block. It does not check
that the `my-agents` plugin is installed; `claude plugin list` shows that.
When Claude Code files of an older version are still in place, `status`
prints one note that tells you to run `cleanup`. The note does not change the
exit code.

### CLAUDE.md that imports AGENTS.md

Claude Code reads a line `@AGENTS.md` in `CLAUDE.md` as an import of
`AGENTS.md`. When `CLAUDE.md` has a line that is exactly `@AGENTS.md`
(surrounding spaces are fine), the installer does not add the block to
`CLAUDE.md`, since Claude Code already gets it through the import:

- With both targets (or with `--codex` too), it writes the block to
  `AGENTS.md` and reports `skip CLAUDE.md (imports AGENTS.md)`.
- With only `--claude`, it writes the block to `AGENTS.md` instead and
  reports `write AGENTS.md (imported by CLAUDE.md)`.

A linked `CLAUDE.md` that points to `AGENTS.md` is also written only once.

In these cases both tools read one file, and Codex does not know the plugin
names. So the block keeps the short agent names (`rails-implementer`), also
when only `--claude` runs. Claude Code then has to match a short name to its
plugin agent (`my-agents:rails-implementer`) by itself. Give `CLAUDE.md` its
own content, without the import or the link, when you want the full names
there.

### Sub-agents and context

Every agent file and the delegation guide say "Start every sub-agent with a
fresh context window". Claude Code does this by default: a sub-agent sees
only the prompt it is given, and only a `fork` inherits the parent's
conversation. Codex does not: in a test on 2026-12-01 a spawned agent
inherited the parent's context. So in Codex the line is a request, not a
guarantee; write each sub-agent's task so it stands on its own.

List the included agents with their tier, models, and efforts:

```sh
my-ruby-coding-agents list
```

Each line shows the agent name, tier, Codex model and effort, Claude model and
effort, and description:

```text
rails-explorer | fast | Codex: gpt-6-luna (low) | Claude: sonnet (low) | Trace a Ruby workflow ...
```

The nineteen agents are `rails-explorer`, `contract-mapper`, `test-designer`,
`rails-implementer`, `api-cli-implementer`, `principal-dev`, `evidence-reviewer`,
`quality-investigator`, `debugger`, `ui-implementer`, `security-mapper`,
`security-reviewer`, `code-archaeologist`, `pr-readiness-checker`,
`chief-of-staff`, `chief-orchestrator`, `coherence-reviewer`, `pr-reviewer`,
and `advisor`.

`coherence-reviewer` reads a diff or plan for coherence with the rest of the
codebase: a second way of doing something that already exists, naming drift,
rules that live only in prose, and traps for the next change. For each finding
it names the cheapest guardrail that would have caught it (a name, a doc line,
a test, a lint rule, a CI check). It and `rails-implementer` use the
[design checklist](docs/design-checklist.md) when a project has a copy in
`docs/`. The checklist gives a fix for each red flag and says when not to
flag one; [evaluation/design_review](evaluation/design_review/README.md)
measures, per rule, how many planted red flags a reviewer finds and how
often it flags code that is fine.

The read-only agents label every claim by its source (a `path:line` they
opened, `CLAIMED by`, `UNVERIFIED`, or `ASSUMPTION`) and say when the briefing
was wrong about the code.

`chief-of-staff` keeps the week plan, the work log, update drafts for your
team and an end-of-week showcase in `NOTES_FOLDER/weeks/`, and answers "what
should I do now" from the plan and the open decisions. It reads who you are,
the team's mission and the weekly rhythm from `NOTES_FOLDER/context/`, so the
gem holds nothing personal. It drafts and never sends. As a subagent it cannot
see the conversation, so the lead briefs it with what was done and why.

`code-archaeologist` researches how and why part of the code works and writes
what it finds into `docs/archaeology/`, one note per topic plus an index. On
later runs it re-checks existing notes against the code and updates or marks
them stale instead of adding duplicates. Its tool list includes `Write` and
`Edit`, so the folder limit is an instruction, not a fence. Add a permission
rule in your tool's settings if you want to enforce it.

`chief-orchestrator` leads one project space: a group of Claude sessions
started together, each with its own name. It hands out one task per message to
the minion sessions named in its instructions, keeps the project's status
files in the notes folder up to date, and checks each result against the
project goal. It does not write code and drafts only. The plugin's
`new_space.rb` script starts such a space in the Herdr desktop app (see
[plugins/my-agents/README.md](plugins/my-agents/README.md)).

`chief-of-staff`, `chief-orchestrator` and `code-archaeologist` can also run
as the main session (see "Start a session as one agent" in
[plugins/my-agents/README.md](plugins/my-agents/README.md)). In Claude Code they can then list the other
sessions working with them and message them, for example to hand work to the
session that writes the code. The other agents cannot, so a read-only reviewer
cannot ask a session with write access to make changes for it.

`pr-readiness-checker` uses the `gh` CLI to read open pull requests on a public
repository and reports which are ready to merge, which need changes from the
contributor, and which need a decision from you. It never merges, labels, or
posts comments. Run it from a checkout where `gh auth status` succeeds.

`pr-reviewer` runs one check of a local pull request review. Seven checks
block approval: a problem statement (the description says which problem it
solves and why, not what the diff does), alignment (no unrelated scope),
logical correctness, business rules, expert guidance (the design and Rails
risk checklists), safety, and size. The business rules check asks, for each
decision the diff adds or changes, which condition someone could remove or
flip while every test stays green (decision tables, MC/DC pairs and a
mutation review done by reading, so it never claims measured coverage). A
missing or weak test is a `should` finding and does not block; only code
that contradicts a rule the description states is a blocker. Code does the
parts that need no model and decides the verdict:

```sh
my-ruby-coding-agents review prepare            # this branch against origin's default branch
my-ruby-coding-agents review prepare --pr 42    # a pull request you checked out with gh pr checkout 42
my-ruby-coding-agents review next tmp/pr-review/<id>
my-ruby-coding-agents review verdict tmp/pr-review/<id>
```

`prepare` writes a bundle to `tmp/pr-review/<id>/` (with a `.gitignore`, so
it is never committed): the title and description, the diff, the changed
files, the size (added plus deleted lines), the safety paths it touches, the
guidance files and the config used. `next` prints one brief per check run
still due; the lead session starts one `pr-reviewer` per brief. The lead
drives the runs because `pr-reviewer` has no tool to start other agents, and
each run needs a fresh context (see Sub-agents and context above). Each run reads the bundle and the code with
read-only tools and writes one JSON result. The logical correctness check
runs up to three times in sequence, each fresh run told what the earlier ones
found, and stops early when a run finds nothing new. `verdict` validates every
result and writes `verdict.json` and a table in `verdict.md`:

| Verdict | When |
| --- | --- |
| `request_changes` | a blocking finding in problem statement, alignment, logical correctness, business rules or expert guidance, also when another result is still missing (the table names the missing run) |
| `needs_human` | otherwise, when a result is missing or invalid, a safety path or change type was hit, or the size is over the limit |
| `approve` | every check passed and the size is within the limit |

Nothing goes to GitHub: you or the author act on the verdict. Settings come
from `.pr-review.yml` at the repository root, read from the base commit so a
change cannot loosen its own review. Every key is optional:

```yaml
size_limit: 150        # added plus deleted lines
size_mode: gate        # report: show the size, never change the verdict
logic_runs: 3          # 1 for a single logical correctness run
safety_paths:          # globs never approved without a person; replaces the defaults
  - db/migrate/**
safety_change_types:   # kinds of change never approved without a person
  - what a customer is charged, paid or refunded
guidance:              # more guidance files, on top of docs/design-checklist.md
  - docs/style.md      # and docs/rails-risk-checklists.md
```

With `size_mode: report` the size row still shows the number and the limit
("212 changed lines, limit 150, reported only"), and a size over the limit no
longer gives `needs_human`. Any other value is an error.

The default safety paths are migrations and the schema, credentials, keys
and `.env` files, `Gemfile`, `Gemfile.lock` and gemspecs, `.github/workflows/`,
and the files the reviewers follow (`.pr-review.yml`, `AGENTS.md`,
`CLAUDE.md`, the two checklists). The default change types are access rules,
deleting or rewriting stored data, what a customer is charged, paid or
refunded, and secrets.
[evaluation/pr_review](evaluation/pr_review/README.md) measures the checks
on small fixture pull requests.

`principal-dev` owns one change from the request to the hand-off. It works in
a fixed order: research (the code, the tests and the history of the area),
a plan for the smallest change, the change itself in the patterns the
codebase already has, the focused tests and then the project's own checks, one
read of its whole diff as a reviewer, and a report of the changed files, what
it verified, its assumptions and what is left open. It stops with
`HANDOFF: open-decision` when the request is unclear or the choice needs a
measurement or an answer from a person. It never pushes, merges, deploys or
posts a comment without your explicit OK, and never skips a failing test to
get a green run. It differs from `rails-implementer`, which implements
approved behavior in assigned files, and from `debugger`, which starts from a
failure and looks for its cause.

`debugger` takes one bug, failing or flaky test, or regression from report
to fix. It reproduces first, with a command it ran and saw fail; uses
`git bisect run` for a regression and the test seed for a flaky test; changes
no code until it can explain each step from cause to failure at `path:line`;
keeps a hypothesis log in its reply; writes a test and sees it fail before the
fix; and fixes the line where the value first goes wrong, not the line that
raised. After
three rejected hypotheses or three fixes that did not work, it stops and
reports instead of trying a fourth. It stops at a diagnosis when told to, or
when the fix would change a deliberate behavior, and it never commits unless
asked, and never pushes, deploys or posts. It differs from
`quality-investigator`, which reads the project's quality tools and reports
read-only, and from `advisor`, which answers one question and edits nothing.
[evaluation/debugger](evaluation/debugger/README.md) compares it with a plain
"please fix it" prompt on fixture bugs with known root causes. Its method
draws on the `systematic-debugging` skill of
[obra/superpowers](https://github.com/obra/superpowers) and the `ce-debug`
skill of
[EveryInc/compound-engineering-plugin](https://github.com/EveryInc/compound-engineering-plugin)
(both MIT), on Andreas Zeller's scientific debugging and delta debugging, and
on David Agans' nine debugging rules. The wording is this project's own.

`advisor` is a read-only consultant for decisions before implementation:
architecture tradeoffs, ambiguous requirements, a bug that stays unexplained
after investigation, or changes that touch correctness, concurrency, or
security. It uses the strongest models (Codex gpt-6-astra, Claude fable) at
medium effort, so the delegation guide tells the lead not to call it for
routine implementation, simple refactoring, or straightforward fixes. An
advisor helps decide before the work; a reviewer judges finished work. Keep
the roles separate to avoid needless calls to the expensive model.

Use the generated delegation guide to choose a focused agent for independent
work. Handle small, coupled tasks yourself; parallelize independent bounded
tasks when the benefit outweighs coordination and token costs. Implementers
may add tests for their changes, with independent review for consequential
work. The names `rails-explorer` and `rails-implementer` also cover standalone
Ruby projects; the fleet keeps the same names across projects.

Models come from a tier table in `templates/models.yml`. Each tier (`fast`,
`investigate`, `implement`, `strong`, `review`, `advise`) sets a model and reasoning effort for
Codex and for Claude, and each agent template names one tier with `tier:`.
Edit `templates/models.yml` to change routing; it is the one place model names
live. The installer builds the model sentence in the delegation guide from the
same table, so the guide, the Codex agent files, and `list` always agree. The
Claude Code agents in the `my-agents` plugin are generated from the same
table when the plugin is built.

Model assignments are starting points, not benchmark-proven rankings. The lead
narrows ambiguous or unsuccessful tasks or uses a stronger available model;
there is no automatic model router.

### Rails risk checks and evaluation

The existing implementation, test, quality, and security roles include focused
Rails checks for query growth, stable pagination, tenant-scoped lookups,
server-owned parameters, retryable jobs, external side effects, and migration
rollout safety. They apply only to the changed behavior and require evidence of
the project's Rails version, database, and queue adapter. The fuller checklist
and official guide links are in [Rails risk checks](docs/rails-risk-checklists.md).

The [Rails review pilot](evaluation/README.md) compares plain prompts with the
role templates on three deliberately faulty Rails excerpts. It retains the
tasks, scoring rubric, raw responses, and measured results. It measures static
defect detection, not implementation success or general productivity; the same
Luna model is used in both conditions to isolate the template content. The
[first results](evaluation/results/2026-10-31/README.md) found all six seeded
defects in both conditions, with no observed detection improvement.

## Plugins

`plugins/advisor` is a plugin for Claude Code and Codex that turns the `advisor`
agent into a workflow. With `/advisor` on, the lead agent writes a briefing and
consults the advisor at four checkpoints: before a major decision, when stuck,
before declaring a change done, and on request. Hooks mark pending edits, log
each consult to `.advisor/log.md`, and nudge once when a turn ends with edits
nobody consulted on.

Install it together with the agents:

```sh
my-ruby-coding-agents install ./my-app --advisor
```

After the usual file writes, `--advisor` adds the plugin to the plugin
commands of each selected tool, with this repository as the marketplace:

```sh
codex plugin marketplace add lucianghinda/my-ruby-coding-agents
codex plugin add advisor@my-ruby-coding-agents
claude plugin marketplace add lucianghinda/my-ruby-coding-agents
claude plugin install my-agents@my-ruby-coding-agents --scope project
claude plugin install advisor@my-ruby-coding-agents --scope project
```

Both tools accept these commands again on later runs. Claude Code records
the plugin in the project's `.claude/settings.json`; Codex enables it in
`~/.codex/config.toml` and caches a copy. A tool missing from `PATH` is
skipped. A failed command stops that tool and makes `install` exit 1.
`--dry-run` prints the commands without running them. Use
`--advisor-source` to point at a checkout of this repository instead of
GitHub, for example while developing the plugin.

The plugin carries the skill and the hooks. The `advisor` agent itself comes
from the regular install: the `my-agents` plugin in Claude Code
(`my-agents:advisor`) and `.codex/agents/advisor.toml` in Codex. See
[plugins/advisor/README.md](plugins/advisor/README.md) for the details.

## Watching your pull requests

The `pr-watch` plugin reports what changed on your open pull requests, in every repository, since the last run: new comments, reviews and review-thread replies from other people, CI turning red or green, merge conflicts, review decisions, commits someone else pushed, and pull requests that were merged or closed. A Ruby script does the watching with `gh`; the `pr-watch` skill reads each event and says what it needs from you, such as the failing test in a CI log. It never writes to GitHub.

```sh
my-ruby-coding-agents install --user --pr-watch
```

In Claude Code, `/loop 10m /pr-watch` checks every ten minutes. To watch without a model, run the script from cron or launchd with `--notify` for a desktop notification; see the [pr-watch skill](plugins/pr-watch/skills/pr-watch/SKILL.md).

## Getting your pull request ready to merge

The `readiness-to-merge` plugin takes one of your own open pull requests and gets it ready: a simplify pass, this gem's own pull request review (`pr-reviewer`, always run; it needs the gem and its agents installed, in Claude Code through the `my-agents` plugin) and a bug-hunting code review, and a review by a second model, each followed by fixes that must not raise the complexity of the changed files (Skunk for Ruby); a check of the commit history against the project's rules; and a risk analysis of what could break on merge and how you would notice, with each risk backed by production data. It commits and pushes the fixes, asks before a force-push, and never merges, approves or posts. `pr-readiness-checker` is its read-only cousin for other people's pull requests.

```sh
claude plugin marketplace add lucianghinda/my-ruby-coding-agents
claude plugin install readiness-to-merge@my-ruby-coding-agents
```

Then `/readiness-to-merge 1234`. The project-specific parts come from the project: add a **Merge readiness** section to `AGENTS.md` or `CLAUDE.md` naming the production evidence source (an agent, skill or MCP that answers questions about production), the commands CI runs, the commit rules and where reports go. Without a production source, every risk says "no production data" rather than a guess. See the [readiness-to-merge skill](plugins/readiness-to-merge/skills/readiness-to-merge/SKILL.md).

## The agents as a plugin

The `my-agents` plugin ships the agents for Claude Code, plus four skills: `route`, the front door that routes a request to the right agent and covers the `chief-of-staff` jobs (main focus, week plan, log, update drafts, showcase, "what now"); `pr-review`, a local pull request review with `pr-reviewer`; `setup`, a check that installs nothing; and `add-minion`, which adds a session with the agent you name to an open Herdr space. Drafts only; it never sends, posts, pushes or merges. `install` installs it for you; without the gem, install it yourself:

```sh
claude plugin marketplace add lucianghinda/my-ruby-coding-agents
claude plugin install my-agents@my-ruby-coding-agents
```

The plugin was named `chief-of-staff` before; the marketplace's `renames` map moves an installed `chief-of-staff` to `my-agents`.

`my-agents` declares `change-workflow` in its `dependencies`, so that one install brings both (in Codex, install `change-workflow` yourself). Then run `/my-agents:setup`: one `ok` or `missing` line per item (Ruby and its version, the review script, where each checklist comes from, `change-workflow`), with the command that fixes each missing one. `rails-implementer` does not need `change-workflow` to work; it uses the two checklists when it finds them.

The plugin does not need the gem. Its `pr-review` skill carries the `review` command (`prepare`, `next`, `verdict`) as a plain Ruby script (Ruby 3.4 or newer, standard library only), and it ships copies of `docs/design-checklist.md` and `docs/rails-risk-checklists.md`, which its agents read when neither `$NOTES_FOLDER/context/` nor the project's `docs/` has them. The agents, the script and the checklists are generated with `bundle exec rake plugin_agents` from `templates/agents/`, `lib/my_ruby_coding_agents/review/` and `docs/`; the agents use the `models.yml` defaults. A `SubagentStart` hook of the plugin gives each agent its memory from `$NOTES_FOLDER/context/agents/<name>.md` at run time (see Agent memory).

The gem and the plugin work together. The plugin has the Claude Code agents and their memory hook. The gem installs the plugin, writes the delegation guide into `CLAUDE.md` and `AGENTS.md`, writes the Codex agent files, and checks the notes folder. Codex plugins cannot ship agents, so in Codex the plugin carries the skills only and the agents come from `my-ruby-coding-agents install`. Gem versions up to 0.9 also wrote Claude Code agent files; see [Upgrading from 0.9](#upgrading-from-09) to remove them. See [plugins/my-agents/README.md](plugins/my-agents/README.md).

## Notes folder

The skills and `chief-of-staff` write documents and the work log to `NOTES_FOLDER`, a folder you pick outside every repository, so nothing they write turns up in a commit. One folder per project or job works well:

```text
$NOTES_FOLDER/
  research/        codebase-research documents
  open-decisions/  open-decision files, one per issue
  handoffs/        handoff files for unfinished sessions, _archive/ once resumed
  retros/          retro-session and retro-week drafts
  specs/           change-spec documents
  codebase/        map, conventions and guardrails notes (code-archaeologist)
  weeks/           plan, log, updates and showcase per week
  context/         your role, the team's mission and rhythm, the rules every
                   agent follows, and checklists (design-checklist.md,
                   rails-risk-checklists.md) read before the repo's docs/
    index.md       shared context, imported by CLAUDE.md (see Agent memory)
    agents/        one memory file per agent (see Agent memory)
  team/            decisions
  templates/       optional starter files, e.g. templates/weeks/ for a new week
```

Set it in your shell profile, then check it and create the subfolders:

```sh
export NOTES_FOLDER="$HOME/notes/my-app"
my-ruby-coding-agents notes --init
```

`notes` exits 1 and says what to fix when the folder is missing or inside a git repository, when Codex's sandbox would block writes to it (`writable_roots`), when Claude Code would ask before every write (`permissions.additionalDirectories`), or when a `skillOverrides` setting hides one of the skills. Whatever is specific to you (name, mission, weekly rhythm, house rules) lives in `context/`, not in this gem; the delegation guide tells every agent to read it first.

Each week `chief-of-staff` helps you pick one **main focus**: the item worth most to the company, its products and your colleagues, broken into one small step per day. It sits at the top of `weeks/<week>/plan.md`, and every agent keeps it in view: they tie their work to it, say when a request pulls away from it, and suggest the next small step when a task ends.

## Agent memory

Each agent can have its own memory in the notes folder. It extends the agent's
built-in instructions with what is specific to you, such as "always run the
system tests" for `rails-implementer`.

```text
$NOTES_FOLDER/context/
  index.md                    shared context for every session
  agents/
    rails-implementer.md      memory of one agent, optional
    security-reviewer.md
```

A memory file is Markdown. It can import other files with `@path` on a line,
relative to the file (`@../design-checklist.md`), absolute, or starting with
`~`. Imports nest at most four levels, and `@` inside code spans or code blocks
is ignored, as in Claude Code. `notes --init` creates `context/agents/` with a
README and a starter `context/index.md`.

The file name is the short agent name in both tools:
`context/agents/rails-implementer.md` is the memory of `rails-implementer` in
Codex and of `my-agents:rails-implementer` in Claude Code.

### Claude Code

The `my-agents` plugin gives each agent its memory at run time. Its
`SubagentStart` hook gives a `my-agents:<name>` agent the text of
`$NOTES_FOLDER/context/agents/<name>.md` when the agent starts. What it cannot
give as text it gives as a list of paths to read first: a memory file longer
than about 9,000 bytes, each file the memory imports, and `context/index.md`
with its imports when that file exists. The hook reads `NOTES_FOLDER` on each
run, so you can move the folder without a new install. See
[plugins/my-agents/README.md](plugins/my-agents/README.md).

The plugin does not check that the agent read the listed files, and its hook
reaches sub-agents only, not the main session. Gem versions up to 0.9 wrote
agent files with hooks that denied every other tool until the memory was
read. This check is gone with those files.

For the main session, `install` adds the shared context to the guide. When
`NOTES_FOLDER` is set and `context/index.md` exists, the managed block in the
Claude guide file (`CLAUDE.md`, or `~/.claude/CLAUDE.md` with `--user`)
imports it with `@<abs>/context/index.md`, so every Claude Code session loads
it. The path is absolute, taken from `NOTES_FOLDER` at install time, so run
`install` again after you move the folder. `AGENTS.md` does not get the
import, since Codex reads `@` lines as plain text; a `CLAUDE.md` that imports
`AGENTS.md` or links to it does not get it either.

The user guide file (`~/.claude/CLAUDE.md`) loads it directly. A project
`CLAUDE.md` importing a notes folder outside the project is a different case:
Claude Code treats that as an external import. In our test a non-interactive
run (`claude -p`) in a project that never approved external imports skipped
the file, while the same import of a file inside the project loaded. Use
`install --user` for the shared context, or approve external imports for the
project in an interactive session.

### Codex

When `NOTES_FOLDER` is set, `install` adds one line at the top of every Codex
agent:

```text
Before anything else, read your memory with the Read tool, fully, plus every file it @-imports: @/abs/notes/context/agents/<name>.md
```

The path is absolute, taken from `NOTES_FOLDER` at install time, so run
`install` again after you move the folder. Without `NOTES_FOLDER` the line is
left out and `install` prints a note.

Codex has the memory line only. Codex hooks can tell which agent is running,
but Codex reads files with shell commands, not a read tool, so a hook cannot
tell whether a file was read in full.

### Checking the imports

`my-ruby-coding-agents notes` reports every `@` import in `context/agents/*.md`
and `context/index.md` that does not resolve or sits more than four levels deep.

## Change workflow skills

Skills for one code change: `codebase-research` (how the code works today, with a `path:line` for every claim), `open-decision` (an issue you looked into but cannot decide yet: options, unknowns and the steps to decide, in one file updated until you decide) and `change-spec` (the spec for a decided change, the brief for `rails-implementer`), plus `handoff`, `handoff-resume` and `handoff-list` to save an unfinished session and continue it later, in Claude Code, Codex or by hand. Two retros look back at finished work and draft changes to the agent's environment (skills, memory and steering files, checks and hooks): `retro-session` for one session and `retro-week` for every Claude Code and Codex session of a week, with repeated friction across sessions first. You start them yourself; they apply nothing without your OK. They read sessions through the [`agent_sessions`](https://github.com/lucianghinda/agent_sessions) gem, which this gem now depends on. Install them with:

```sh
my-ruby-coding-agents install ./my-app --skills
```

They write to the folder in `NOTES_FOLDER`, outside the repository. See the [change-workflow plugin README](plugins/change-workflow/README.md).

## Development

After checking out the repository, run `bin/setup`, then `bundle exec rake` to
run the tests and RuboCop. `bundle exec rake docs` regenerates the Markdown API
docs in `doc/` and `llms.txt`; both ship inside the gem, so commit them.
`bin/prepare_release` runs the whole gate and builds the gem into `pkg/`.
`bundle exec rake branchproof` runs the tests under
[Branchproof](https://github.com/lucianghinda/branchproof) and lists decisions
in `lib/` that the tests do not fully exercise. CI runs the same analysis.

## License

Released under the MIT License. See [LICENSE.txt](LICENSE.txt).
