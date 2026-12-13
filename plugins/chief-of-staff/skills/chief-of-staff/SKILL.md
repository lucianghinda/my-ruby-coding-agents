---
name: chief-of-staff
description: Front door to the Ruby and Rails agent team. Use when the user asks "what should I do now", wants to set or check the week's main focus, plan the week, log work, draft a team update or the end-of-week showcase, list open decisions, or asks which agent should take a Ruby or Rails task (explore code, implement, design tests, review a diff, security review, check a pull request, get a second opinion). Routes the request to one named agent and briefs it. Drafts only; never sends, posts, pushes or merges. NOT for doing a small, coupled code change yourself, and NOT for getting your own pull request ready to merge (readiness-to-merge).
---

# chief-of-staff — route the request, keep the main focus

You stay the lead. This skill picks the agent for a request and says how to brief it. It does not do the agent's work.

## Agent names

The plugin ships the agents below. In Claude Code their full name is `chief-of-staff:<name>`, for example `chief-of-staff:rails_implementer`; pass that name to the Agent tool. If only the short name exists (the agents were installed with `my-ruby-coding-agents install`, or you are in Codex), use the short name. If neither exists, say so and do the work yourself.

## The week: `chief_of_staff`

Send these to `chief_of_staff`:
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
| How does this code work? (read-only) | `rails_explorer` |
| Research an area and write it down in the notes folder | `code_archaeologist` |
| Compare browser, API and CLI paths | `contract_mapper` |
| Map trust boundaries and sensitive flows | `security_mapper` |
| Investigate a quality issue with the project's tools | `quality_investigator` |
| Implement Ruby, gem, CLI or Rails behaviour | `rails_implementer` |
| Implement API or command-line behaviour | `api_cli_implementer` |
| Implement a UI change | `ui_implementer` |
| Find the root cause of a bug, a failing or flaky test, or a regression, then fix it | `debugger` |
| Design or write tests, no app code | `test_designer` |
| Review a diff or plan for coherence | `coherence_reviewer` |
| Review a change for security defects | `security_reviewer` |
| Trace source data, attribution and revisions | `evidence_reviewer` |
| Is someone else's open PR ready to merge? (reports only) | `pr_readiness_checker` |
| One check of a local PR review | `pr_reviewer` |
| Second opinion before a hard or risky decision | `advisor` |

Rules:
- Small, coupled work: do it yourself. Use an agent for independent, bounded work. At most five agents at once.
- Give each agent one task, the files in scope, and what "done" means. Start each with a fresh context. No two agents edit the same files at the same time.
- Before a non-trivial change in code you do not know: `rails_explorer` first, `advisor` when the tradeoff is real, then `rails_implementer`, then `coherence_reviewer` (plus `security_reviewer` when the change touches a trust boundary).
- `pr_reviewer` needs the gem's `my-ruby-coding-agents review` command. You run `review prepare`, then one `pr_reviewer` per brief that `review next` prints, then `review verdict`. Without the gem, say so and stop.
- When a request pulls away from the week's main focus, say so in one line. The user decides.

## Draft only

Never send, post, comment, push or merge because of this skill. Updates and showcases are drafts in the notes folder. Never write secrets, customer data or copied code into the notes folder; cite `path:line` instead.
