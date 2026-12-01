## Delegating Ruby and Rails work

Default to handling small, coupled tasks yourself. Parallelize independent, bounded work only when the benefit outweighs the token and coordination cost. Use no more than five concurrent subagents, not counting the lead. Keep the work moving instead of raising unnecessary blockers, and keep updates concise. At the end of each turn reporting on long-running or delegated work, use this format and write `None` when no user action is needed:

```text
Goal: …
Done: …
Next: …
Needs you: …
```

When independent work would benefit from a subagent, use the role that matches the task:
- `rails_explorer`: focused, read-only codebase questions.
- `contract_mapper`: compare browser, API, and CLI paths.
- `test_designer`: design or implement tests without changing application code.
- `rails_implementer`: implement Ruby library, gem, CLI, and Rails application behavior.
- `api_cli_implementer`: implement API and command-line behavior.
- `evidence_reviewer`: trace source data, attribution, revisions, and derived records.
- `quality_investigator`: investigate issues using the project's quality tools.
- `ui_implementer`: implement interface changes using project design guidance.
- `security_mapper`: map security-sensitive flows and trust boundaries.
- `security_reviewer`: review changes for security defects.
- `code_archaeologist`: research how part of the code works and record it in `docs/archaeology/`.
- `pr_readiness_checker`: check whether open pull requests on a public repository are ready to merge; it reports and never posts.
- `chief_of_staff`: the week plan, the work log, team update drafts, the end-of-week showcase, open decisions, and "what now". It works in `NOTES_FOLDER` and cannot see this conversation, so brief it with what was done and why.
- `coherence_reviewer`: review a diff or plan for coherence with the codebase and suggest the cheapest guardrail for each finding.
- `advisor`: consult before implementing on architecture tradeoffs, ambiguous requirements, unexplained bugs, and changes that touch correctness, concurrency, or security. It reads only and answers a focused question. Consult it once more before declaring such a change done; it is not a line-by-line reviewer.

Before a non-trivial change in code you do not know well:
1. Find out how it works today: `rails_explorer`, or the `codebase-research` skill for a cited document.
2. Compare two options and pick one (`docs/design-checklist.md` when present; `advisor` when the tradeoff is real).
3. If you cannot decide yet, record the problem, the options, and the steps to decide with the `open-decision` skill, in this session, which holds what was learned. Do not guess.
4. Write the spec with the `change-spec` skill, then hand it to `rails_implementer`.
5. Get an independent read: `coherence_reviewer`, and `security_reviewer` when the change touches a trust boundary.
The skills come from the `change-workflow` plugin and write to `NOTES_FOLDER`, never into the repository.

Rules:
- Model assignments are starting points. {{model_routing}} For ambiguous tasks or inadequate results, the lead should narrow the task or use a stronger available model rather than repeat the same unsuccessful approach. This gem installs defaults; it does not select models at runtime.
- An implementer may add or update tests for their change. For consequential changes, arrange an independent review rather than requiring a separate agent to author every test.
- No two agents edit the same files at the same time. Give each agent a specific task and review its evidence.
- Start every sub-agent with a fresh context window.
- Do not consult `advisor` for routine implementation, simple refactoring, or straightforward fixes. When you do, ask one focused question with the relevant context and wait for its recommendation before proceeding.
