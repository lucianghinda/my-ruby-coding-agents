## [Unreleased]

- The sessions that `new_space.rb` and `add_session.rb` open show in Herdr's
  agents list also when your Claude Code settings have
  `CLAUDE_CODE_DISABLE_TERMINAL_TITLE`, which turns off the status report
  that list reads. Their terminal title is the session name.
- `chief-orchestrator`, the lead of a space, has no `tools` line any more, so
  it gets every tool of your Claude Code session, MCP servers included. That
  includes tools that send or change things; "drafts only" rests on its
  instructions and your permission settings.
- New target `--agy` for Google's Antigravity CLI. `install`, `status`,
  `list`, `notes` and `cleanup` accept it. It writes `.agents/agents/*.md`
  and the block in `AGENTS.md`; with `--user` it writes to
  `~/.gemini/config`, which `AGY_CONFIG_DIR` moves. Without the flag,
  `install` still sets up only Codex and Claude Code.
- The model sentence in the delegation guide names the AGY model of each
  tier, so `status` reports `AGENTS.md` and `CLAUDE.md` as outdated until
  you run `install` again.
- The `advisor` and `change-workflow` plugins have a root `hooks.json` for
  AGY. Claude Code and Codex keep using `hooks/hooks.json`.
- `readiness-to-merge` ships the skills `simplify` and `code-review` for
  tools without them, and runs `codex review` as the second model when it
  does not run in Codex itself.
- The findings in a review's `verdict.md` are easier to read. Each one has its
  own heading and separate Problem, Fix, What can go wrong and Evidence
  blocks; before, all of it was one paragraph. Evidence keeps its line breaks.
- A review finding has an optional `fix`, text or null, also in
  `verdict.json`. Results without it stay valid. `pr-reviewer` now writes
  short sentences and one quote per line.
- The design checklist has a new rule 13, "Check input where it enters": fix
  a gap at the entry point that let the value in, and let lower code check
  only what its own result depends on. It never asks to remove a model
  validation, a database constraint, a permission check or a check between
  systems. Rules 1 to 12 keep their numbers.
- `security-reviewer` names the entry point of an input defect and looks at
  its siblings for the same gap. For injection, path and URL defects the
  primary fix stays the safe API where the value is used.
- The design review evaluation scores rule 13, with one case it must catch
  and one near miss it must leave alone.
- Plugin versions: `my-agents` 0.6.11 (it was 0.6.5), `advisor` 0.1.4,
  `change-workflow` 0.3.3, `readiness-to-merge` 0.2.3, `pr-watch` 0.1.2.

## [0.12.0] - 2026-12-22

- The `my-agents` plugin has the skill `/my-agents:add-minion <agent>`: it
  opens one more session with that agent in an open Herdr space, the
  current one unless you name another. `/my-agents:add-minion list` shows the
  agents. Only the user starts it.
- `add_session.rb --list-agents [DIR]` lists the agents a session can start
  as, from the plugin, the folder and `~/.claude/agents`. The lead of a new
  space gets the command, and `chief-orchestrator` uses it to choose a role.
  `install` rewrites the Codex agent file `chief-orchestrator.toml`.
- The lead of a space counts every session of the space as its minion, also
  one with another role and one it did not open. It reads the live list
  (every session whose name starts with `<slug>_`); before, it knew only the
  sessions from its start and the ones it added itself.
- `add_session.rb` refuses an agent that does not exist (exit 2). Before, it
  opened a session without the role's instructions.
- `add_session.rb` names a session in a tab like `principal dev` with `_`
  in place of the space.
- Plugin version: `my-agents` 0.6.5 (it was 0.6.4).

## [0.11.0] - 2026-12-17

- New review check `business_rules`. For each business decision a change
  adds or changes (compound conditions, guard clauses, conditional
  validations, policies, scopes, job guards, side effects), `pr-reviewer`
  asks which condition someone could remove or flip while every existing
  test stays green, and whether the assertions would see it. Findings carry
  a type in `rule`: `missing_protection`, `weak_assertion` and
  `ambiguous_requirement` are `should` and never change the verdict;
  `defect` (the code contradicts a rule the description states) is a
  blocker. The check runs in every review, so `review next` prints one more
  brief and `verdict.md` has one more row. It reads code only and never
  claims measured coverage.
- `readiness-to-merge` writes the test a `business_rules` gap names, checks
  it fails with the mutation in place, and lists the gaps still open under
  a new "Rules without a test" line of the assessment.
- The PR review eval has two new fixture cases (`rules_cancel_refund_pending`,
  `nm_rules_reminder_guards`) and reports business-rule gaps flagged at
  near-miss lines. Saved runs from before the check replay with a pass for it.
- `chief-orchestrator` leads more firmly. It asks for the goal when the
  space has no brief, shows the user its first tasks and waits once for the
  OK before the first hand-out, tells the user when a minion did not report
  `ready`, gives each of several minions its own git worktree (a branch
  checked out in the shared folder changes it for every session), gives a
  minion a task its role accepts, decides what the goal lets it decide and
  takes the rest to the user as one question, and reports after each
  finished task. `install` rewrites the Codex agent file
  `chief-orchestrator.toml`.
- `new_space.rb` of the `my-agents` plugin names its sessions with the
  space name first, so the sessions of one space sort together:
  `<slug>_orchestrator` and `<slug>_minion_<n>` (they were
  `orchestrator_<slug>` and `minion-<n>_<slug>`). A session with a role
  other than `principal-dev` is named after the role: `pr-reviewer` gives
  the tab `pr-reviewer` and the session `<slug>_pr_reviewer`, and a second
  one `pr-reviewer-2` and `<slug>_pr_reviewer_2`.
- `new_space.rb` finds the project brief from the space name. Without
  `--project`, the space `"Choose Ruby"` uses
  `$NOTES_FOLDER/projects/choose_ruby/project.md` or
  `projects/choose-ruby/project.md` when one exists. When none exists the
  space still starts, and every session is told the path that was looked
  for. A brief that is found but not valid stops the script with exit 2.
- The `my-agents` plugin has `scripts/add_session.rb`: it adds one session
  to a space that `new_space.rb` opened. It finds the open space by name in
  the Herdr desktop app, opens one more tab and starts a named `claude`
  session there with the text and memory of `--role` (default
  `principal-dev`) and the `## This space` section. With `--skill NAME` the
  session loads that skill first. The new session sends the lead `ready`
  with its name and role, and the script prints the name. The lead of a
  space gets the command in its `## This space` section, and
  `chief-orchestrator` uses it only when the approved plan names it or the
  user asks. A space has at most six tabs besides the lead's.
- In a space, each session is told that the folder is shared and never to
  type into another session's terminal (`hc send`, `hc keys`); text that a
  session or a tool put into its tab is not the user's OK. A minion is told
  that a task from its lead is not the user's OK to push, merge, deploy or
  post a comment. The lead's first message asks for its plan before it
  hands out work.
- `new_space.rb` and `add_session.rb` start each session with
  `DISABLE_AUTO_UPDATE=true`, so the oh-my-zsh update question does not
  stop a tab before claude starts.
- Plugin versions: `my-agents` 0.6.4 (it was 0.6.1) and `readiness-to-merge`
  0.2.2 (it was 0.2.1, for the `business_rules` step). `advisor` 0.1.3,
  `change-workflow` 0.3.2 and `pr-watch` 0.1.1 did not change.

## [0.10.0] - 2026-12-16

Read this before you upgrade from 0.9. The steps are in the README under
"Upgrading from 0.9": update the gem, run `cleanup --dry-run`, run
`cleanup`, then run `install`. `docs/migration-prompt.md` has a prompt that
lets an agent do these steps with you.

- **Breaking:** every agent name uses hyphens, not underscores:
  `rails-implementer`, `chief-of-staff`, `pr-reviewer` and so on (15 agents;
  `advisor` and `debugger` keep their names). This changes the Codex files
  `install` writes (`.codex/agents/rails-implementer.toml`), the `name` in
  each file and the names in the delegation guide. Prompts, scripts and
  settings that start an agent by its old name (`claude --agent
  chief_of_staff`, `subagent_type: "pr_reviewer"`) need the new name.
- **Breaking:** `install` no longer writes Claude Code agent files. The
  `my-agents` plugin is now the only source of the Claude Code agents.
  `install` with the Claude target writes no `.claude/agents/*.md` and no
  hook script. It writes the managed block in `CLAUDE.md` and installs the
  plugin: it runs
  `claude plugin marketplace add lucianghinda/my-ruby-coding-agents` and
  `claude plugin install my-agents@my-ruby-coding-agents --scope project`
  (`--scope user` with `--user`). `--dry-run` prints the commands and runs
  none. When `claude` is not on `PATH`, `install` skips the commands, prints
  them to run later and exits 0; a failed command exits 1. Codex is not
  changed: it still gets `.codex/agents/*.toml` and `AGENTS.md`.
- **Breaking:** the `chief-of-staff` plugin is now named `my-agents`. Its
  agents are `my-agents:<name>` (they were `chief-of-staff:<name>`). Its
  skills are `/my-agents:route` (it was `/chief-of-staff:chief-of-staff`),
  `/my-agents:pr-review` and `/my-agents:setup`. The Claude Code marketplace
  has a `renames` entry, so an installed `chief-of-staff` moves to
  `my-agents` when the marketplace updates. Codex has no such entry: in
  Codex, remove `chief-of-staff` and install `my-agents`. Prompts, settings
  and scripts that name `chief-of-staff:<agent>` or
  `/chief-of-staff:<skill>` need the new names.
- **Breaking:** agent memory files follow the agent name:
  `$NOTES_FOLDER/context/agents/rails_implementer.md` is now
  `rails-implementer.md`. `cleanup` renames them; until then the agent does
  not read its memory.
- **Breaking:** the memory hooks in Claude Code agent files are gone. Up to
  0.9 each installed Claude agent had hooks that denied every other tool
  until the agent had read its memory file. Now a `SubagentStart` hook of
  the plugin gives each agent its memory when it starts: the text of
  `$NOTES_FOLDER/context/agents/<name>.md`, and as a list of paths to read
  what it cannot pass as text (a memory file over 9,000 bytes, the files it
  imports with `@path`, and `context/index.md` with its imports). The hook
  needs `ruby` on the `PATH`, never stops an agent, and does not check that
  the agent read a file it got as a path. Codex agents keep their memory
  line.
- The delegation block in `CLAUDE.md` names each agent as `my-agents:<name>`,
  because Claude Code does not accept the short name of a plugin agent. The
  block in `AGENTS.md` keeps the short names. When both tools read one file
  (`CLAUDE.md` imports `AGENTS.md`, or is a link to it), the block keeps
  the short names.
- New command `my-ruby-coding-agents cleanup [DIR]` removes what older
  versions left behind: the agent files under the 15 old underscore names
  (`.md` for Claude Code, `.toml` for Codex), the Claude Code agent files
  under the current names, and the hook script
  `hooks/my-ruby-coding-agents/memory_check.rb`. It removes only a generated
  file nobody edited. It keeps and reports an edited file, a file without
  the gem's marker and a symlink, and it keeps the hook script while a kept
  agent file still uses it. With `NOTES_FOLDER` set it renames memory files
  from the old names, skips a rename when the new file already exists, and
  reports each `@path` import that still names an old memory file; it does
  not edit notes. It never touches current Codex agent files, `CLAUDE.md`,
  `AGENTS.md` or settings. `--codex`, `--claude` and `--user` work as for
  `install`, `--dry-run` prints the same lines with `would`, there is no
  `--force`, and the exit code is 0.
- `install` never removes the files an older version wrote. While
  gem-written Claude Code agent files or the hook script are still in place,
  `install` and `status` print one note that names the `cleanup` command.
  The note does not change the exit code.
- New option `install --no-plugin` skips the `my-agents` plugin commands.
  `--advisor`, `--skills` and `--pr-watch` work as before and add their
  plugin to the same run.
- `status --claude` checks only the `CLAUDE.md` block. It does not check
  that the plugin is installed. A full `status` prints 21 lines (19 Codex
  agent files and the two guide files).
- New `docs/migration-prompt.md`: a prompt to paste into Claude Code or
  Codex on a machine set up with 0.9 or older. The agent runs `cleanup` and
  `install` with `--dry-run` first, asks before each real run, and reports
  the files that were kept and the old agent names in your own files. It
  edits no notes, guide files or scripts.
- New agent `principal-dev` (implement tier). It owns one change from the
  request to the hand-off, in a fixed order: research, plan, change, verify,
  a coherence check of its own diff, and a report. It stops with
  `HANDOFF: open-decision` when the request is unclear or the choice needs a
  measurement or a person, and it never pushes, merges, deploys or posts a
  comment without the user's explicit OK. Use `rails-implementer` for
  approved behavior in assigned files.
- New agent `chief-orchestrator` (investigate tier). It leads one project
  space of named Claude sessions: it hands out one task per message to its
  minions with `SendMessage`, keeps the project's status files in the notes
  folder up to date and checks each result against the project goal. It
  does not write code and drafts only. No eval yet. There are now 19
  agents.
- The `my-agents` plugin has `scripts/agent_body.rb <name>`: it prints the
  instructions of one plugin agent, for a script that starts a session with
  `claude --append-system-prompt`. `--with-memory` also prints the agent's
  memory, the files it imports and the shared rules, all as text. `--list`
  prints the names.
- The `my-agents` plugin has `scripts/new_space.rb`. It opens a space in the
  Herdr desktop app with a `chief-orchestrator` lead and its minions
  (`principal-dev` by default), each a named `claude` session that gets its
  role's text and memory. `--project NAME` reads
  `$NOTES_FOLDER/projects/NAME/project.md` for the folder, the files to read
  and keep, and the minions.
- The `route` and `pr-review` skills of `my-agents`, the `advisor` skill,
  and the `readiness-to-merge` and `codebase-research` skills name plugin
  agents in full (`my-agents:coherence-reviewer`). `review next` names both
  forms of the reviewer agent.
- README: Codex loads a project's `.codex/agents` only in a trusted project.
- Plugin versions: `my-agents` 0.6.1 (it was `chief-of-staff` 0.1.2),
  `advisor` 0.1.3, `change-workflow` 0.3.2, `pr-watch` 0.1.1 and
  `readiness-to-merge` 0.2.1.

## [0.9.0] - 2026-12-15

- `review verdict` no longer hides a known blocker: when a logical
  correctness run holds a blocker and a later run is missing or invalid, the
  verdict is `request_changes` (it was `needs_human`) and the table names the
  run. With no known blocker a missing run still gives `needs_human`.
- New agent `debugger` (`implement` tier): takes a bug, a failing or flaky
  test, or a regression from report to fix. It reproduces first, uses
  `git bisect run` and test seeds, keeps a hypothesis log, writes a test and
  sees it fail before the fix, fixes the root cause instead of the place the
  error shows, and stops after three rejected hypotheses. It never pushes,
  deploys or posts. Listed in the delegation guide.
- New eval `evaluation/debugger`: three fixture bugs with known root causes
  (a symptom trap, a regression to bisect, an order-dependent flaky test),
  hidden checks that catch a symptom-only fix, a deterministic scorer, and a
  run of the agent against a plain "please fix it" prompt. On 2026-12-11 both
  found every root cause; only the agent wrote regression tests first (5 of 6
  runs, plain 0 of 6), for $0.98 in all.
- New plugin `chief-of-staff` (0.1.0): every agent `install` writes, for
  Claude Code without the gem, plus a `chief-of-staff` skill that routes a
  request to the right agent and covers the week (main focus, plan, log,
  update and showcase drafts, "what now"). Drafts only. The agent files are
  generated from `templates/agents/` by `rake plugin_agents` (models.yml
  defaults, no memory line, no hooks) and a test fails when they drift.
  Codex plugins cannot ship agents, so in Codex it carries the skills only.
- `chief-of-staff` needs no gem: its `pr-review` skill carries the `review`
  command as a plain Ruby script (Ruby 3.4 or newer, standard library
  only), and it ships both checklists, read when neither the notes folder
  nor the project's `docs/` has them. `rake plugin_agents` copies both from
  `lib/` and `docs/`; a test fails when they drift.
- `chief-of-staff` declares `change-workflow` in `dependencies` (plugin
  manifest and marketplace entry), so one install brings both in Claude Code.
- New skill `/chief-of-staff:setup`: checks Ruby, the review script, where
  each checklist comes from and `change-workflow`, one `ok` or `missing`
  line each with the fix command. Installs nothing.
- `.pr-review.yml` takes `size_mode: gate | report`. `gate` is the default
  and behaves as before. With `report` the size row of `review verdict`
  shows the number and the limit ("212 changed lines, limit 150, reported
  only") and never changes the verdict. Any other value is an error.
- Agent templates use `{{review}}`, `{{review_prepare}}`,
  `{{design_checklist}}` and `{{rails_risk_checklist}}`, so the gem and the
  plugin render the same template with their own words. `install` output
  is unchanged.
- CI runs the chief-of-staff review script end to end on Ruby 3.4, the
  oldest Ruby it supports (`skills/pr-review/test/`, also in `rake skills`).
- `review` takes the program name it prints and a fallback folder for the
  checklists; the gem's command behaves as before.
- The advisor skill accepts `chief-of-staff:advisor` as well as `advisor`.
- `evaluation/pr_review` has a second, harder set next to the twelve fixtures
  (which reached 12/12): eight real cases from public history, replayed where
  a known bug existed, with the later fix as ground truth and three near
  misses. `run.rb` takes `--set fixtures|real|all` and `--checks`, scores
  known `should`/`nit` problems apart from blockers, has an `estimate`
  command that prices a run without calling a model, and stops before a
  spend cap with `--max-usd`. First run on 2026-12-13 (logic check only, 32
  calls, $5.94): 1 of 5 expected bugs reported as a blocker, 3 to 5 of 5
  reported at their lines at any severity, no near miss flagged. The check
  sees the real bugs but grades most of them `should`.
- `pr_readiness_checker`'s description names the `readiness-to-merge` plugin
  for getting your own pull request ready, so the two point at each other.
- New plugin `readiness-to-merge`: gets your own open pull request ready to
  merge. A simplify pass, this gem's own PR review, always run (`pr_reviewer`:
  problem statement, alignment, logical correctness, guidance, safety, size)
  and taken again after the fixes (read check by check: size and safety
  areas are risks in the closing assessment, never a verdict; only an open
  blocker gives `Not ready`), plus a bug-hunting code review, and a
  second-model review, each with fixes that must not raise the changed files'
  complexity. The PR review runs on the local branch (`review prepare
  --base`, with the PR's title and description), so the fix commits that are
  not pushed yet are reviewed too. A commit-history
  check against the project's rules; a risk analysis of what could break and
  how you would notice, backed by the production evidence source the project
  names in a "Merge readiness" section (none: "no production data", never a
  guess). Commits and pushes fixes, asks before a force-push, never merges,
  approves or posts.
- Plugin versions at this release: `chief-of-staff` 0.1.2 and
  `readiness-to-merge` 0.2.0.

## [0.8.0] - 2026-12-08

- New agent `pr_reviewer` and command `my-ruby-coding-agents review`
  (`prepare`, `next`, `verdict`): a local pull request review with six
  blocking checks (problem statement, alignment, logical correctness, expert
  guidance, safety, size). Code prepares the inputs, counts the size, matches
  the safety paths and decides the verdict (`approve`, `needs_human`,
  `request_changes`) from one JSON result per check run; a missing or invalid
  result never approves. The logical correctness check runs up to three times,
  each run told what the earlier ones found. Nothing is posted to GitHub.
- `.pr-review.yml` (optional, read from the base commit) sets the size limit
  (default 150 changed lines), the number of logic runs, the safety paths and
  change types, and extra guidance files.
- `evaluation/pr_review`: 12 fixture pull requests with ground truth per
  check, a runner over `claude -p` and deterministic scoring. First results
  (Opus, two rounds, $7.76 with two earlier passes): 12/12 verdicts after
  one fix to the safety wording; a second and third logic run found no new
  blocker.

## [0.7.0] - 2026-12-07

- `change-workflow` 0.3.1: `retro-week/scripts/session_digest.rb` uses `agent_sessions` 0.5 and drops
  its own workarounds for 0.4: tool failures come from the gem's error flag,
  Codex interrupts from its recorded stops (only user stops count), and
  `--session` finds a session through the gem. An id prefix that matches
  more than one session now names them all instead of picking one. Codex
  still records no denials or hook blocks, so for Codex those come from the
  output text only.
- The gem now depends on `agent_sessions` (~> 0.5). The digest says
  `gem install agent_sessions` when it finds an older version.
- Upgrading: run `gem update my-ruby-coding-agents` (it brings
  `agent_sessions` 0.5) and update the plugin
  (`claude plugin marketplace update my-ruby-coding-agents`, then
  `claude plugin update change-workflow@my-ruby-coding-agents`). You need
  both.
- The design checklist (`docs/design-checklist.md`) has a new rule 12,
  "Obvious code: names and consistency" (generic names, one name for two
  things, values with no unit). Rules 1 to 11 keep their numbers.
- Every rule now has a fix, and where the book says a rule can be taken too
  far, a "Don't flag" line (a dispatcher with the same signature, a long but
  deep method, a short repeat, an option callers need, an error the caller
  needs). New red flags: overexposure and an interface that mirrors the
  stored data (rule 1), instance variables shared by many methods (rule 4),
  conjoined methods (rule 8), many exception types from one method (rule 9),
  and one design for a non-trivial implementation (rule 10). The checklist
  also says to judge how modules work together, not their size, and has a
  short Ruby example of a shallow method.
- `coherence_reviewer` skips a red flag when its "Don't flag" line applies
  and reports the fix; `rails_implementer` applies the fix for each Finish
  red flag or says why it kept it.
- Add `evaluation/design_review/`: 27 small cases (a true positive for every
  rule, six near misses, three clean cases), a runner that sends them to a
  reviewer through `claude -p` and scores precision and recall per rule, and
  a first run comparing the old and new checklist with Opus (one run per
  arm; rules 1 to 11: same recall, precision 0.50 to 0.71).

## [0.6.0] - 2026-12-04

- `change-workflow` 0.3.0 adds two retro skills, adapted from Matt Pocock's
  `retro` skill (MIT). `retro-session` looks at one session (the current one,
  or one you name by id, path or "yesterday's session in repo X") and drafts
  changes to the agent's environment, each with the file, the change and the
  evidence, most severe first. `retro-week` reads every Claude Code and Codex
  session of a week (this week, last week, an ISO week or a date range) and
  drafts the repeated friction across sessions, learnings, skill updates,
  memory and steering updates, new checks or hooks, and what worked, ranked by
  frequency times cost. Both write to `NOTES_FOLDER/retros/`, apply nothing
  without your OK, and start only when you ask for them.
- `retro-week/scripts/session_digest.rb` prints a short digest per session
  (prompts, tool calls, failed and denied calls, hook blocks, corrections,
  skills, tokens). It needs Ruby 3.2 or newer and the `agent_sessions` gem.
- The gem now depends on `agent_sessions` (~> 0.4), so installing it brings
  the digest's dependency. With the plugin alone, run
  `gem install agent_sessions`.
- `notes --init` also creates `retros/`, and `notes` reports a
  `skillOverrides` setting that hides either retro skill.
- Upgrading: update the plugin to get the retro skills
  (`claude plugin marketplace update my-ruby-coding-agents`, then
  `claude plugin update change-workflow@my-ruby-coding-agents`). The retro
  skills need Ruby 3.2 or newer.

## [0.5.1] - 2026-12-04

- `chief_of_staff` and `code_archaeologist` can list and message the other
  Claude Code sessions working with them, so a session started as one of them
  can hand work to another session. The other agents still cannot message
  sessions.

## [0.5.0] - 2026-12-04

- Add agent memory: one optional file per agent in
  `NOTES_FOLDER/context/agents/<name>.md`, which can `@`-import other files.
  With `NOTES_FOLDER` set, `install` adds a line at the top of every agent that
  names its memory file. Claude agents also get frontmatter hooks that run
  `memory_check.rb`, installed next to the agents folder: other tools are denied
  until the memory and its imports are read in full, and an agent that answers
  without reading them is sent back once. Codex agents get the line only.
- The Claude guide file imports `NOTES_FOLDER/context/index.md` when it exists.
- `notes --init` also creates `context/agents/` with a README and a starter
  `context/index.md`; `notes` reports `@` imports that do not resolve or sit
  more than four levels deep.
- Upgrading: set `NOTES_FOLDER`, run `notes --init`, then run `install` again
  so agents get the memory line and hooks.

## [0.4.0] - 2026-12-02

- Add the `change-workflow` plugin with three skills for one code change:
  `codebase-research` (a cited document on how the code works today),
  `open-decision` (an issue with options and no decision yet, kept in one
  file until it is decided) and `change-spec` (the spec for a decided
  change). They write to `NOTES_FOLDER`, never into the repository.
- `install --skills` installs it; `--plugin-source` replaces
  `--advisor-source`, which stays as an alias.
- `rake skills` runs the skills' own test suites, and the default task runs it.
- `install --user` and `status --user` use the tool home folders (`~/.codex`,
  `~/.claude`, or `CODEX_HOME` and `CLAUDE_CONFIG_DIR`) instead of a project,
  for repositories that must not get agent files. Plugins then install with
  Claude Code's user scope.
- Add the `notes` command: checks that `NOTES_FOLDER` is set, exists, sits
  outside any git repository, is writable in Codex's sandbox and listed in
  Claude Code's `additionalDirectories`, and that no `skillOverrides` setting
  hides a skill. `notes --init` creates the standard subfolders.
- Add `chief_of_staff`, which keeps the week plan, work log, update drafts and
  showcase in `NOTES_FOLDER/weeks/` and reads everything personal (owner,
  mission, rhythm) from `NOTES_FOLDER/context/`. It drafts and never sends.
- Add `coherence_reviewer` and `docs/design-checklist.md` (design rules after
  Ousterhout's *A Philosophy of Software Design*, in this project's words).
  `rails_implementer` plans and finishes with the checklist when a project has
  it, and hands off to `open-decision` instead of guessing.
- The read-only agents label every claim by its source and say when the
  briefing was wrong. The delegation guide gains a five-step order for a
  non-trivial change: explore, compare options, record an open decision if
  needed, spec, independent review.
- Add the `pr-watch` plugin and `install --pr-watch`: a script that reports
  new comments, reviews, replies, CI failures and recoveries, merge conflicts,
  review decisions, pushes by others, and merged or closed PRs across all your
  open pull requests since the last run, with `--notify` for a desktop
  notification, and a skill that explains each event. Read-only on GitHub.
- `chief_of_staff` keeps a weekly main focus (the most valuable item, with one
  small step per day) and the delegation guide keeps it in view in every
  session. With `NOTES_FOLDER` set, agents read its `context/` rules first,
  look for the design and Rails checklists there before the repository's
  `docs/`, and `code_archaeologist` writes to `$NOTES_FOLDER/codebase/`.
- `change-workflow` 0.2.0 adds `handoff`, `handoff-resume` and
  `handoff-list`: save an unfinished session to `$NOTES_FOLDER/handoffs/`
  (or a folder the request names) and continue from it in a later session.
  `notes --init` creates `handoffs/`. In Claude Code, `PreCompact` and
  `SessionStart` hooks save a handoff before compaction and load it back.
- The README explains that Codex passes the parent's context to a spawned
  agent, so "start every sub-agent with a fresh context window" is a request
  there; Claude Code starts sub-agents fresh.

## [0.3.0] - 2026-10-31

- Resolve advisor Git exclusions in linked worktrees and preserve existing
  exclusion entries without a trailing newline.
- Track shell tools as potential advisor edits, match advisor identities
  exactly (including plugin namespaces), and recover from malformed state.
- Make supplied history evidence explicit in advisor briefings while keeping
  the advisor's restricted tools.
- Add focused Rails risk checks to existing implementation, test, quality,
  and security roles, with version and adapter checks.
- Bump the advisor plugin to 0.1.1 so Codex refreshes its cached copy.
- Add three static Rails review tasks and retain measured plain-prompt versus
  role-template results, scoring criteria, and raw responses.

## [0.2.0] - 2026-10-31

- Add `code_archaeologist`, which researches part of a codebase and keeps
  notes in `docs/archaeology/`, and `pr_readiness_checker`, which checks whether open
  pull requests on a public repository are ready to merge, using `gh`, and
  reports without posting.
- Add the `review` model tier (Codex gpt-6.1-sol medium, Claude opus medium)
  for `pr_readiness_checker`.
- Add `advisor`, a read-only consultant for decisions before implementation,
  and the `advise` model tier (Codex gpt-6-astra medium, Claude fable medium)
  it uses. The delegation guide says when to consult it and when not to.
- Add `plugins/advisor`, a plugin for Claude Code and Codex with an `/advisor`
  skill, hooks, and a briefing template, so the lead consults the advisor at
  checkpoints and gets a nudge when it declares work done without one.
- Add `install --advisor`, which runs each tool's plugin commands to install the
  advisor plugin from this repository, and `--advisor-source` to point at a
  local checkout instead.

## [0.1.0] - 2026-10-30

First release.

- Add a CLI that installs ten Ruby and Rails coding agents for Codex
  (`.codex/agents/*.toml`) and Claude Code (`.claude/agents/*.md`) from one
  Markdown template per agent. Agents cover Ruby gems, libraries, and
  command-line tools as well as Rails applications.
- Add a delegation guide to `AGENTS.md` and `CLAUDE.md` between marker
  comments, so repeated installs replace the block instead of duplicating
  it. Skip `CLAUDE.md` when it imports `AGENTS.md` with an `@AGENTS.md`
  line. Write once when `CLAUDE.md` is a symlink to `AGENTS.md`.
- Route models through a tier table in `templates/models.yml` (`fast`,
  `investigate`, `implement`, `strong`). Each agent names a tier; the
  guide's model sentence is generated from the table. Claude uses Sonnet
  for routine work and Opus for security review.
- Stamp every generated agent file with a content hash. `install` refreshes
  unedited files, skips edited ones unless `--force` is given, and supports
  `--codex`, `--claude`, and `--dry-run`.
- Add `status` to report each file as missing, up to date, outdated, or
  edited. It exits 1 when an install is needed.
- Add `list` to show each agent's tier, models, efforts, and description.
- Tell every agent to start sub-agents with a fresh context window.
- Require Ruby 4.0 or newer. No runtime dependencies.
