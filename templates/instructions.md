## Delegating Ruby and Rails work

Default to handling small, coupled tasks yourself. Parallelize independent, bounded work only when the benefit outweighs the token and coordination cost. Use no more than five concurrent subagents, not counting the lead. Keep the work moving instead of raising unnecessary blockers, and keep updates concise. At the end of each turn reporting on long-running or delegated work, use this format and write `None` when no user action is needed:

```text
Goal: …
Done: …
Next: …
Needs you: …
```

When `NOTES_FOLDER` is set, it is the user's notes folder, outside every repository:
- Read `$NOTES_FOLDER/context/` once per session before acting. It says whose work this is, the team's mission, the weekly rhythm, and the rules every agent follows (for example what may never be sent, pushed or copied). Those rules win over the defaults here; the repository's own rules still win for code.
- Keep the week's main focus in mind in every interaction: the one item in `$NOTES_FOLDER/weeks/<YYYY>-W<NN>/plan.md` under `Main focus`, chosen as the most valuable for the company, its products and the user's colleagues. Tie your work to it where it fits, say in one line when a request pulls away from it (the user decides), and when a task ends, suggest the next small step toward it. If there is no main focus for the week, suggest asking `chief-of-staff` to set one.
- Documents and notes that agents create go there, never into the repository.

When independent work would benefit from a subagent, use the role that matches the task:
- `rails-explorer`: focused, read-only codebase questions.
- `contract-mapper`: compare browser, API, and CLI paths.
- `test-designer`: design or implement tests without changing application code.
- `rails-implementer`: implement Ruby library, gem, CLI, and Rails application behavior.
- `api-cli-implementer`: implement API and command-line behavior.
- `principal-dev`: own one change from the request to the hand-off, when nobody has researched or planned it yet. It researches, plans the smallest change, makes it, runs the project's checks, reads its own diff as a reviewer, then reports. Use `rails-implementer` when the behavior is approved and the files are assigned.
- `evidence-reviewer`: trace source data, attribution, revisions, and derived records.
- `quality-investigator`: investigate issues using the project's quality tools.
- `debugger`: trace a bug, a failing or flaky test, or a regression to its cause. It reproduces first, keeps a hypothesis log, proves the cause with a failing test, then makes the smallest fix, and stops after three rejected hypotheses. Use `quality-investigator` to read the project's quality tools and reports, and `advisor` for a second opinion on a question.
- `ui-implementer`: implement interface changes using project design guidance.
- `security-mapper`: map security-sensitive flows and trust boundaries.
- `security-reviewer`: review changes for security defects.
- `code-archaeologist`: research how part of the code works and record it in the notes folder (`$NOTES_FOLDER/codebase/`, else `docs/archaeology/`).
- `pr-readiness-checker`: check whether open pull requests on a public repository are ready to merge; it reports and never posts.
- `chief-orchestrator`: leads one project space of named Claude sessions and talks to them with `SendMessage`. It runs as the main session of that space (the plugin's `new_space.rb` starts it); do not start it as a subagent.
- `chief-of-staff`: the week plan, the work log, team update drafts, the end-of-week showcase, open decisions, and "what now". It works in `NOTES_FOLDER` and cannot see this conversation, so brief it with what was done and why.
- `coherence-reviewer`: review a diff or plan for coherence with the codebase and suggest the cheapest guardrail for each finding.
- `pr-reviewer`: one check of a local pull request review. You drive the runs, since `pr-reviewer` cannot start other agents and each run needs a fresh context: run `my-ruby-coding-agents review prepare` (`--pr N` for a checked-out pull request), then `my-ruby-coding-agents review next <bundle>`, and start one `pr-reviewer` per brief it prints, with the brief as its whole task. Repeat `review next` until every run has a result, then run `my-ruby-coding-agents review verdict <bundle>` and show its table. The verdict comes from code and stays local: never approve, comment or post on GitHub because of it.
- `advisor`: consult before implementing on architecture tradeoffs, ambiguous requirements, unexplained bugs, and changes that touch correctness, concurrency, or security. It reads only and answers a focused question. Consult it once more before declaring such a change done; it is not a line-by-line reviewer.

Before a non-trivial change in code you do not know well:
1. Find out how it works today: `rails-explorer`, or the `codebase-research` skill for a cited document.
2. Compare two options and pick one (the design checklist when present: `$NOTES_FOLDER/context/design-checklist.md`, else `docs/design-checklist.md`; `advisor` when the tradeoff is real).
3. If you cannot decide yet, record the problem, the options, and the steps to decide with the `open-decision` skill, in this session, which holds what was learned. Do not guess.
4. Write the spec with the `change-spec` skill, then hand it to `rails-implementer`.
5. Get an independent read: `coherence-reviewer`, and `security-reviewer` when the change touches a trust boundary.
The skills come from the `change-workflow` plugin and write to `NOTES_FOLDER`, never into the repository.

Rules:
- Model assignments are starting points. {{model_routing}} For ambiguous tasks or inadequate results, the lead should narrow the task or use a stronger available model rather than repeat the same unsuccessful approach. This gem installs defaults; it does not select models at runtime.
- An implementer may add or update tests for their change. For consequential changes, arrange an independent review rather than requiring a separate agent to author every test.
- No two agents edit the same files at the same time. Give each agent a specific task and review its evidence.
- Start every sub-agent with a fresh context window.
- Do not consult `advisor` for routine implementation, simple refactoring, or straightforward fixes. When you do, ask one focused question with the relevant context and wait for its recommendation before proceeding.
