# Design checklist

Design rules for planning a change, finishing it, and reviewing it. `rails_implementer` uses them when it plans and before it reports done, `coherence_reviewer` when it reviews, and `advisor` when it weighs options. Copy this file into a project's `docs/` to use it there; the agents consult it when present. The project's own rules (`AGENTS.md`, `CLAUDE.md`, linters, conventions) win when they disagree, and the agent says so.

Source: the ideas, and the chapter names below, come from John Ousterhout, *A Philosophy of Software Design*, chapters 1 to 11. The wording and the check questions are this project's. Read the book for the reasoning.

## The core rule

Every design element (a class, method, argument, config option, layer or file) must remove more complexity than it adds.

Complexity shows up in three ways:
- **Change amplification:** one change needs edits in many places.
- **Cognitive load:** how much someone must know before they can make a change safely. For an agent, that is the context it must load first.
- **Unknown unknowns:** it is not obvious what to change, or what you need to know. For an agent, that is what its context leaves out.

It comes from dependencies and from obscurity.

## The rules

A red flag is a question, not a verdict. When there is a good reason, say so and move on.

| # | Rule (book chapter) | Check question | Red flags | Used at |
|---|---|---|---|---|
| 1 | **Deep modules** (4) | What must a caller know to use this? Is that much less than what it does? | The interface says as much as the code (a shallow module) | Plan, Finish, Review |
| 2 | **Write down the informal interface** (4) | Is there anything a caller must know (side effects, call order, constraints) that the signature does not say? Is it written next to the code? | A constraint that lives only in someone's head or only in the caller | Finish, Review |
| 3 | **No false abstractions** (4) | Which details matter to a caller? Are those visible, and everything else hidden? | A simple-looking API that callers misuse | Plan, Review |
| 4 | **Information hiding** (5) | Which design decision does this module own? Does any other module also know it? | Two modules that both know one format or rule (leakage). A split by order of steps (read, change, write) instead of by knowledge | Plan, Review |
| 5 | **Somewhat general-purpose** (6) | What is the simplest interface that covers every current need? How many situations will use it? Is it still easy for today's need? | A method made for one caller. Special cases the normal path could cover. Special-purpose code inside a general mechanism | Plan, Finish, Review |
| 6 | **Different layer, different abstraction** (7) | Does each layer offer something its neighbour does not? | A method that only passes its arguments on. A decorator that only wraps. A variable threaded through many calls (use a context object or the object's own state) | Finish, Review |
| 7 | **Pull complexity down** (8) | Can the module decide this itself instead of the caller? | A new config option with no default, or one the caller cannot choose better than the module | Plan, Review |
| 8 | **Together or apart, by knowledge** (9) | Do these pieces share information, get used together, or only make sense side by side? Does each method do one thing completely? | A method split only because of its length. Two methods you must read together to understand either. Repeated code | Finish, Review |
| 9 | **Fewer places that handle errors** (10) | Can the error be defined away, handled once at a low level, or left to crash? | A new exception every caller must handle. Rescue blocks scattered across callers | Plan, Finish, Review |
| 10 | **Design it twice** (11) | Were at least two interface options compared? | A non-trivial interface with one design considered | Plan |
| 11 | **Strategic, not tactical** (3) | Does this only work, or is it also a design the next change can build on? | A quick fix that adds a small kludge "for now" | Finish, Review |

## How the agents use it

- **Plan:** for a non-trivial change, compare two interface options (rule 10), choose with rules 1, 3, 4, 5, 7 and 9, and say in one line why the choice removes more complexity than it adds.
- **Finish:** check your own diff against the red flags of rules 1, 2, 5, 6, 8, 9 and 11. Name each one you found and what you did about it, or why you kept it.
- **Review:** check the diff against every rule. Report a finding as `rule <#>: <red flag>` with `path:line` and a concrete failure scenario.

## Guardrails a check could enforce

Some red flags can be caught by a tool instead of a reader: methods whose body is a single call with the same arguments (rule 6), near-duplicate code (rule 8; `flay` for Ruby), config options added without a default (rule 7), and the number of rescue sites per module (rule 9). Turning a recurring finding into such a check is usually cheaper than catching it in every review.
