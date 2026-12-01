# The agent briefs

## Which reader you are

This file has two readers, and it matters which one you are.

**If something told you to read this file and follow it, you are an agent.** The preamble and the
three briefs below are addressed to you: they are your instructions, not a template. Take the one
that matches the job you were given — or all three, in order, if you were told to do all three —
and ignore "Running them" and "When a return is bad" at the end, which are about launching agents.
Your boundary came with your prompt, not from here.

**If you are the coordinator, launching agents**, use these as the prompts you send. Send them
yourself, one `Agent` call per contract area, all in one message, so there is only ever one copy
of the brief.

Everything here is deliberately plain and self-contained, so it works with the generic `Explore` and
`general-purpose` agents rather than needing custom agent types installed.

Three kinds of agent, and the order they run in is not decoration:

| Kind | Question | Agent type | Cost |
|---|---|---|---|
| **locate** | where does this live | `Explore` | cheap, wide |
| **read** | how does it work today, step by step | `general-purpose` | expensive, narrow |
| **pattern** | how does this repo already do this kind of thing | `general-purpose` | medium |

`locate` first, because a `read` agent sent at an area whose files nobody has named spends its
whole context looking for the door. `pattern` last, and only where the change will need something
to copy.

## The preamble — every agent's standing instructions

The coordinator puts this at the top of every brief, unchanged. An agent sent here follows it as
written.

```
You are documenting how this code works today, for a research document somebody will read before
they change it. You are not reviewing it and not improving it.

- Do NOT suggest changes, improvements, or refactors.
- Do NOT critique the code or say what is wrong with it.
- Do NOT explain what you think the author should have done.
- If something looks like a bug, record it as an observation with the two path:line references
  that disagree, and move on. Do not investigate it further and do not propose a fix.

Every fact you return must carry a `path:line` you actually opened. If you did not open it, either
open it or label the fact `UNVERIFIED`.

Your boundary is: <EXACT PATHS FROM THE CONTRACT ROW>

The boundary is what you are responsible for DOCUMENTING. It is not a limit on what you may read or
cite. You may open and cite anything in this repository that supports a fact about YOUR area — the
schema for a column the area reads, the migration that added it, the spec that pins the behaviour, a
caller in another component. That is correct behaviour, not overreach. The test is: is the subject of
this fact my area? If yes, cite whatever proves it.

What you must not do is document somebody else's area — walk its code, describe how it works, or
return facts whose subject is that area. When you find something important whose subject sits outside
your area, put one line in the `Crossings` section naming the path and move on.

One fact is one claim on one citation. If a sentence carries a second claim that lives on a different
line, make it two facts. A later pass re-opens every line you cite and grades the whole statement
against that one line, so a fact whose three claims are scattered over twenty lines either gets waved
through or gets rejected whole — and both outcomes lose you the work.

Ruby structure comes from the rubydex MCP tools (`search_declarations`, `get_declaration`,
`get_file_declarations`, `find_constant_references`), not from grep. Use grep for strings, comments,
config, and prose — never to answer "what calls this".

If those tools are not available to you, do not quietly substitute grep and present the result as
structure. Say in your return that rubydex was unavailable, and label every structural finding as
string-found: grep proves that a name appears somewhere, never that something calls something.

Returning `skip` is a real answer. If your area contains nothing that bears on the question, say
`VERDICT: skip` and give the reason plus what you searched for. That is a useful result, not a
failure, and it is recorded as coverage.

Return at most <N> facts. Fewer, verified, beats more, plausible.
```

`<N>`: 8 for a `read` agent, 15 for a `locate` agent, 3 for a `pattern` agent.

## locate — where does this live

```
<PREAMBLE>

Find where <SUBJECT> lives in this repository. Do not explain how it works — that is somebody
else's job. Just find it, precisely.

Return, each with a path and a line:
1. The entry points. Where does this behaviour start today — a controller action, an API endpoint,
   a job, a listener, a rake task, a console-only path? If the behaviour does not exist yet, name
   where its nearest sibling lives.
2. The objects that carry it: classes, modules, concerns, models.
3. The data: tables, columns, migrations, and any enum or constant that encodes the states.
4. The wiring: config files, YAML, initialisers, schedules, event subscriptions.
5. The specs that cover it, and say how many.
6. Any markdown or comment in the repo that states a rule about it.

Then list what you searched for and did NOT find. That list is as useful as the hits — it is what
stops the next person assuming something exists.
```

## read — how does it work today

```
<PREAMBLE>

Describe how <SUBJECT> works today, in plain words, as a numbered walk from the entry point to the
data. Start from: <PATH FROM THE LOCATE AGENT>

For each step: what happens, and the `path:line` where it happens. If a step is a condition, say
what the two branches do. If a step depends on a feature flag, a permission, or a config value, say
which one and where it is read.

Then answer these, each with a citation, and say plainly when the answer is "I could not tell":
- What is the input, and where does validation happen?
- What is written, and in what order? Is it in a transaction?
- What happens on failure — does it raise, return, log, retry, or silently do nothing?
- What runs later as a result — a job, an event, a listener, a callback?
- What is the current behaviour at the edges: nil, empty, zero, a boundary date, a duplicate call?
- Which of this is pinned by a spec, and which is not? Name the spec files.

Never summarise a file you did not open. If you ran out of context before finishing the walk, say
where you stopped — a walk that stops at step 6 and says so is useful; one that quietly guesses
steps 7 to 9 is not.
```

## pattern — how does this repo already do this

```
<PREAMBLE>

Find two or three places where this repository ALREADY does the kind of thing described below, so
somebody changing the code has a real example to follow rather than inventing a style.

Looking for: <THE SHAPE — e.g. "a service that reads a per-subscription setting and falls back to the
account's", "an API entity exposing a nullable field that PATCH must also accept">

For each example: the path, the line range, the code quoted verbatim (up to 20 lines), and one
sentence on what makes it the pattern here — how the repo names it, where it lives, how it is
tested.

Prefer recent examples over old ones, and say the date of the most recent commit that touched each
so a reader can tell current convention from legacy. If two examples contradict each other, return
both and say they differ; do not pick a winner.

If nothing in the repo does this, say so and say what you searched for. "There is no existing
pattern" is a load-bearing finding — but only when it comes with the search terms.
```

## What an agent returns

Exactly this shape, so the returns can be merged and compared.

```markdown
## AREA: <A3 — name>
## VERDICT: covered | skip
## REASON (skip only): <why, and what you searched for>

## FACTS
1. <statement in plain words> — `path/to/file.rb:<line>`
2. <statement> — `path/to/file.rb:<start>-<end>`
...

## WALK (read agents only)
1. <what happens> — `path:line`
...

## NOT PINNED BY ANY SPEC
- <behaviour> — searched <where>

## CROSSINGS (noted, not followed)
- <what, and the path> — belongs to <area, or "no area yet">

## SEARCHED FOR AND DID NOT FIND
- <term or question> — <where you looked>

## OBSERVATIONS
- <two things that disagree, both cited> — no interpretation
```

## Running them

*Coordinator only. If you were sent here as an agent, you are done — stop reading.*

- **One agent per area, launched together** so they run concurrently. Bound the number to the
  lanes you can actually coordinate — 4 to 6 at a time is plenty. Beyond that you stop reading the
  returns properly, which defeats the point.
- **Wait for all of them before synthesising.** Merging half the returns and then adding the rest
  produces a document whose sections were written against different pictures.
- **Do not kill a slow agent that is producing.** Slow and thorough is the good case.
- **Save every return verbatim** to `$WORK/02-agents/<area-id>.md` before you use it. When the
  audit later disputes a fact you need to know whether the agent got it wrong or you did.

## When a return is bad

You will get bad returns. These three are the common ones and they are all recoverable:

| What you see | What it means | What to do |
|---|---|---|
| Confident prose, few or no citations | The agent summarised from names and shapes rather than reading | Send it back with the specific files, or read them yourself. Do not promote any of it. |
| A citation that does not resolve | Invented, or the line moved | Drop the fact. If it matters, verify it yourself. One bad citation in a return means check the others. |
| A fact bundling three claims over twenty lines | The brief's one-claim rule was skipped | Split it yourself and check each part against its own line. Do not accept it whole because most of it is right — that is how a wrong line reaches the reader as evidence. |
| Facts documenting another area | The agent followed a crossing | Keep what is about its own area, whatever it cited to prove it. Move the rest into `Crossings` and decide whether it needs its own contract row. |

An agent that returns three verified facts is worth more than one that returns twelve you now have
to check. Say so in the brief, and mean it when you read the returns.
