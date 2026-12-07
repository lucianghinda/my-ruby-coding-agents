# Change workflow plugin

Three skills for one code change, in this order, three for carrying an unfinished session over to the next one, and two retros that look back at finished sessions. Each one links to the one before it and never repeats it.

| Skill | Answers | Writes |
| --- | --- | --- |
| `codebase-research` | How does this area work today, and what must a change respect? Every claim cites a `path:line` someone opened, or carries a label (`CLAIMED by`, `UNVERIFIED`, `ASSUMPTION`). | `$NOTES_FOLDER/research/<date>/<label>-research/` |
| `open-decision` | We looked into a problem and found options, but cannot decide yet. What are the options, what is unknown, and which steps would settle it? One living file per issue, updated after each step until the owner decides. | `$NOTES_FOLDER/open-decisions/<label>.md` |
| `change-spec` | The change is decided: requirements, objects, contracts, decision tables, call flow, test cases and a verify step per piece. It is the brief for `rails_implementer`. | `$NOTES_FOLDER/specs/<date>/<label>-spec/` |

Skip `open-decision` when the choice is already clear.

| Skill | Does | Writes |
| --- | --- | --- |
| `handoff` | Saves where an unfinished session stands: goal, current state, key decisions, modified files, failed approaches, files to read, next steps and open questions. | `$NOTES_FOLDER/handoffs/<date>-<topic>.md` |
| `handoff-resume` | Picks the latest unrestored handoff (preferring this repository), checks it against `git status`, archives it and continues from its next steps. | moves it to `handoffs/_archive/` |
| `handoff-list` | Lists active and archived handoffs. Read-only. | nothing |

A folder named in the request wins over `handoffs/`. A handoff links to an `open-decision` file rather than copying its options. The handoff skills come from [rubypowers](https://github.com/lucianghinda/rubypowers).

In Claude Code the plugin also saves a handoff before compaction. `hooks/hooks.json` runs `scripts/handoff_hook.rb`: `PreCompact` writes `handoffs/<date>-<topic>-compact-<session>.md` with the repo, branch, head and modified files, and marks the other sections to fill (one file per session; a later compaction refreshes the head and modified files and keeps what was filled in); `SessionStart` (matcher `compact`) loads it back and asks the model to fill them. Without `NOTES_FOLDER` it writes nothing. The script uses only the standard library and runs on Ruby 2.6 and later. Codex has no compaction hook, so there you run `handoff` yourself; do the same before closing any session with unfinished work. The hooks are tested by driving the script, not inside a live Claude Code compaction.

Two skills look back at finished sessions and draft changes to the agent's environment: skills, memory and steering files, checks and hooks. Only you start them (`disable-model-invocation: true` in Claude Code, `allow_implicit_invocation: false` in Codex), and they apply nothing until you say which proposals to take.

| Skill | Does | Writes |
| --- | --- | --- |
| `retro-session` | A retro on one session: the current one, or one you name by id, path or "yesterday's session in repo X". Each candidate names the file, the change and the evidence from the session, most severe first. | `$NOTES_FOLDER/retros/<date>-<topic>-session.md` |
| `retro-week` | A retro on every Claude Code and Codex session of a week (the current ISO week, `last week`, an ISO week or a date range): repeated friction across sessions first, then learnings, skill updates, memory and steering updates, new checks or hooks, and what worked, ranked by frequency times cost and linked to the sessions. | `$NOTES_FOLDER/retros/<YYYY>-W<NN>.md` |

Both find and read sessions with `skills/retro-week/scripts/session_digest.rb`, which prints a short digest per session (project, times, prompts, tool calls, failed and denied calls, hook blocks, corrections, skills and tokens) through the [`agent_sessions`](https://github.com/lucianghinda/agent_sessions) gem. The script needs Ruby 3.2 or newer and that gem. Installing the `my-ruby-coding-agents` gem brings it along; with the plugin alone, run `gem install agent_sessions`, or the script says so and exits 1. Run `session_digest.rb --help` for its options.

The retro skills are adapted from the `retro` skill in [Matt Pocock's skills](https://github.com/mattpocock/skills), used under the MIT License:

> MIT License
>
> Copyright (c) 2026 Matt Pocock
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## Where documents go

Every skill writes to `NOTES_FOLDER`, a folder you choose outside the repository, so research and specs never turn up in `git status` or in a commit. Set it in your shell profile:

```sh
export NOTES_FOLDER="$HOME/notes/my-app"
```

A folder named in the request wins for that run. When neither is set, the skill stops and asks; it never picks a folder. In Codex, add the folder to `writable_roots` in `~/.codex/config.toml`, or the sandbox blocks the writes. In Claude Code, add it to `permissions.additionalDirectories`. `my-ruby-coding-agents status` checks both.

## Run them in the main session

`open-decision` records what a conversation learned, so it runs in the session that holds that conversation; a subagent starts with a fresh context. The other two may run anywhere. An agent that ends with options and no decision says `HANDOFF: open-decision — <issue>`.

## Install

```sh
my-ruby-coding-agents install --skills
```

Or by hand: `claude plugin marketplace add lucianghinda/my-ruby-coding-agents`, then `claude plugin install change-workflow@my-ruby-coding-agents`; in Codex, `codex plugin marketplace add …` and `codex plugin add change-workflow@my-ruby-coding-agents`.

The scripts need `ruby` on PATH and use only the standard library (`call_graph.rb` uses the `rubydex` gem when present and says so when it is not), except `session_digest.rb`, which needs the `agent_sessions` gem (0.5 or newer). Each skill has its own Minitest suite; `bundle exec rake skills` runs them.
