---
name: route
description: Routes a request to one agent of the Ruby and Rails agent team; the front door of the my-agents plugin. Use when the user asks "what should I do now", wants to set or check the week's main focus, plan the week, log work, draft a team update or the end-of-week showcase, list open decisions, or asks which agent should take a Ruby or Rails task (explore code, implement, design tests, review a diff, security review, check a pull request, get a second opinion). Only routes: it names the agent and says how to brief it; the chief of staff role is the agent my-agents:chief-of-staff, not this skill. Drafts only; never sends, posts, pushes or merges. NOT for doing a small, coupled code change yourself, and NOT for getting your own pull request ready to merge (readiness-to-merge).
---

# route: pick the agent for the request, keep the main focus

You stay the lead. This skill only routes: it picks the agent for a request and says how to brief it. It does not do the agent's work, and it is not the chief of staff. That role is the agent `my-agents:chief-of-staff`; this skill sends the week's work to it.

## Agent names

The plugin ships the agents below. Each one is written with its full name, `my-agents:<name>`. In Claude Code pass exactly that name to the Agent tool: it rejects the short name of a plugin agent. Drop the `my-agents:` prefix only where the agents have none: in Codex, and in Claude Code when the plugin's agents are missing and the agents were installed with `my-ruby-coding-agents install`. If neither name exists, say so and do the work yourself.

## The week: `my-agents:chief-of-staff`

Send these to `my-agents:chief-of-staff`:
- set or check the week's **main focus** (the one item worth most this week, one small step per day);
- the week plan (`weeks/<YYYY>-W<NN>/plan.md`);
- a log entry for work just done (`log.md`);
- a team update draft (`updates/`);
- the end-of-week showcase (`showcase.md`);
- open decisions, and "what now".

It works only in the notes folder (`$NOTES_FOLDER`). If `NOTES_FOLDER` is empty and the user names no folder, ask for one; never pick one and never write into a repository. It cannot see this conversation, so brief it with what was done, why, and the result or link. For "what now", show its answer with today's step toward the main focus first.

## Code work: pick one agent

| Request | Agent |
| --- | --- |
| How does this code work? (read-only) | `my-agents:rails-explorer` |
| Research an area and write it down in the notes folder | `my-agents:code-archaeologist` |
| Compare browser, API and CLI paths | `my-agents:contract-mapper` |
| Map trust boundaries and sensitive flows | `my-agents:security-mapper` |
| Investigate a quality issue with the project's tools | `my-agents:quality-investigator` |
| Implement Ruby, gem, CLI or Rails behaviour | `my-agents:rails-implementer` |
| Implement API or command-line behaviour | `my-agents:api-cli-implementer` |
| Own one change nobody has researched or planned yet, from request to hand-off | `my-agents:principal-dev` |
| Implement a UI change | `my-agents:ui-implementer` |
| Find the root cause of a bug, a failing or flaky test, or a regression, then fix it | `my-agents:debugger` |
| Design or write tests, no app code | `my-agents:test-designer` |
| Review a diff or plan for coherence | `my-agents:coherence-reviewer` |
| Review a change for security defects | `my-agents:security-reviewer` |
| Trace source data, attribution and revisions | `my-agents:evidence-reviewer` |
| Is someone else's open PR ready to merge? (reports only) | `my-agents:pr-readiness-checker` |
| One check of a local PR review | `my-agents:pr-reviewer` |
| Lead a group of Claude sessions on one project | not a sub-agent: start a space with `scripts/new_space.rb`, where `my-agents:chief-orchestrator` is the main session |
| Second opinion before a hard or risky decision | `my-agents:advisor` |

Rules:
- Small, coupled work: do it yourself. Use an agent for independent, bounded work. At most five agents at once.
- Give each agent one task, the files in scope, and what "done" means. Start each with a fresh context. No two agents edit the same files at the same time.
- Before a non-trivial change in code you do not know: `my-agents:rails-explorer` first, `my-agents:advisor` when the tradeoff is real, then `my-agents:rails-implementer`, then `my-agents:coherence-reviewer` (plus `my-agents:security-reviewer` when the change touches a trust boundary).
- `my-agents:pr-reviewer` runs inside a local review: load the `pr-review` skill (`/my-agents:pr-review`). It runs the plugin's review script with plain `ruby`, no gem.
- When a request pulls away from the week's main focus, say so in one line. The user decides.

## Draft only

Never send, post, comment, push or merge because of this skill. Updates and showcases are drafts in the notes folder. Never write secrets, customer data or copied code into the notes folder; cite `path:line` instead.
