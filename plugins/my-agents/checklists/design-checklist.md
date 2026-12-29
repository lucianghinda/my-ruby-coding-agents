# Design checklist

Design rules for planning a change, finishing it, and reviewing it. `rails-implementer` uses them when it plans and before it reports done, `coherence-reviewer` when it reviews, `pr-reviewer` in its expert guidance check, and `advisor` when it weighs options. Copy this file into a project's `docs/` to use it there; the agents consult it when present. The project's own rules (`AGENTS.md`, `CLAUDE.md`, linters, conventions) win when they disagree, and the agent says so.

Source: the ideas, and the chapter names below, come from John Ousterhout, *A Philosophy of Software Design*, chapters 1 to 11. The wording, the check questions and the Ruby examples are this project's. Read the book for the reasoning. Rule 13 is not from the book; it comes from a discussion between engineers about where to fix an input bug.

## The core rule

Every design element (a class, method, argument, config option, layer or file) must remove more complexity than it adds.

Complexity shows up in three ways:
- **Change amplification:** one change needs edits in many places.
- **Cognitive load:** how much someone must know before they can make a change safely. For an agent, that is the context it must load first.
- **Unknown unknowns:** it is not obvious what to change, or what you need to know. For an agent, that is what its context leaves out.

It comes from dependencies and from obscurity.

Judge how modules fit together and what each one hides, not their size. Small classes and short methods are not a goal: each one adds an interface to learn. That advice was tuned for people typing code; an agent writes a long method as easily as a short one. A long method or class is fine when its interface is small and it reads in clear parts.

## The rules

A red flag is a question, not a verdict. When there is a good reason, say so and move on.

| # | Rule (book chapter) | Check question | Red flags | Used at |
|---|---|---|---|---|
| 1 | **Deep modules** (4) | What must a caller know to use this? Is that much less than what it does? | The interface says as much as the code (a shallow module). The common use forces callers to learn rare options (overexposure). The interface mirrors the internal data, so callers do the work | Plan, Finish, Review |
| 2 | **Write down the informal interface** (4) | Is there anything a caller must know (side effects, call order, constraints) that the signature does not say? Is it written next to the code? | A constraint that lives only in someone's head or only in the caller | Finish, Review |
| 3 | **No false abstractions** (4) | Which details matter to a caller? Are those visible, and everything else hidden? | A simple-looking API that callers misuse | Plan, Review |
| 4 | **Information hiding** (5) | Which design decision does this module own? Does any other module also know it? | Two modules that both know one format or rule (leakage). A split by order of steps (read, change, write) instead of by knowledge. Inside a class, an instance variable that many methods read and write | Plan, Review |
| 5 | **Somewhat general-purpose** (6) | What is the simplest interface that covers every current need? How many situations will use it? Is it still easy for today's need? | A method made for one caller. Special cases the normal path could cover. Special-purpose code inside a general mechanism | Plan, Finish, Review |
| 6 | **Different layer, different abstraction** (7) | Does each layer offer something its neighbour does not? | A method that only passes its arguments on. A decorator that only wraps. A variable threaded through many calls | Finish, Review |
| 7 | **Pull complexity down** (8) | Can the module decide this itself instead of the caller? | A new config option with no default, or one the caller cannot choose better than the module | Plan, Review |
| 8 | **Together or apart, by knowledge** (9) | Do these pieces share information, get used together, or only make sense side by side? Does each method do one thing completely? | A method split only because of its length. Two methods you must read together to understand either (conjoined methods). Repeated code | Finish, Review |
| 9 | **Fewer places that handle errors** (10) | Can the error be defined away, handled once at a low level, or left to crash? | A new exception every caller must handle. Rescue blocks scattered across callers. Many kinds of exceptions from one method (each one is part of its interface) | Plan, Finish, Review |
| 10 | **Design it twice** (11) | Were at least two options compared, for the interface and, when it matters, for the implementation (simplicity, speed)? | A non-trivial interface or implementation with one design considered | Plan |
| 11 | **Strategic, not tactical** (3) | Does this only work, or is it also a design the next change can build on? | A quick fix that adds a small kludge "for now" | Finish, Review |
| 12 | **Obvious code: names and consistency** (2) | Can a reader understand this without reading where it is used? Does each name mean one thing everywhere? | A generic name that says nothing (`data`, `info`, `result`, `time`). One name used for two things. A value whose unit or format is not stated (seconds or milliseconds, cents or euros, UTC or local). The same thing named or done two ways | Finish, Review |
| 13 | **Check input where it enters** (not from the book) | Where does this value enter the system, and does that entry point enforce its type? Does each method below check only what its own result depends on? | An entry point (a controller, a job, a CLI command) that passes on any string where a stricter type exists and nothing on the way checks it. A gap at an entry point fixed only deep in the stack. The same check copied into several layers. A low-level method that learns a business type only to validate it | Plan, Finish, Review |

## Fixes, and when not to flag

Each rule has a fix. Where a rule can be taken too far, "Don't flag" says when the red flag is not a problem. Check it before you report a finding.

1. **Deep modules.** Fix: merge a shallow method or class into its caller or into a deeper neighbour; give rare options defaults so the common case needs none; offer the operations callers need, not the stored fields. Don't flag: a short interface over a big body; that is the goal. Length is not the problem.
2. **Informal interface.** Fix: write the constraint next to the code (a method comment, a guard that raises early), or remove it (the method does the setup itself).
3. **False abstractions.** Fix: make visible the detail that callers' correctness depends on (in the name, a return value or a keyword), and hide the rest.
4. **Information hiding.** Fix: merge the classes that share the knowledge, or move it into one new class that owns it. Split by what each piece must know, not by the order the steps run. Inside a class, touch each instance variable in few methods, and let each private method own one piece of knowledge. Don't flag: a value that different callers need to see or set differently; hiding it would be wrong. Steps that run in order but each own a different decision.
5. **Somewhat general-purpose.** Fix: make the interface general enough for the current callers and no more. Push special cases up into the caller (a controller, a job) or down into an adapter, out of the general code. Let the normal path handle the special case.
6. **Different layer, different abstraction.** Fix for a pass-through method: let callers use the lower class directly, move work so each layer has its own job, or merge the two. For a decorator: put the feature in the base class, merge it with its one use, merge it into an existing decorator, or make it a separate class. For a pass-through variable: a context object, given to constructors and kept by the objects that need it, with read-only fields. Don't flag: the same signature on a dispatcher that picks one of several implementations, or on several classes that implement one interface (adapters, strategies).
7. **Pull complexity down.** Fix: compute the value in the module; when it cannot, give it a default so most callers never set it. Pull complexity down only when it belongs to the module's job, removes code elsewhere, and makes the interface simpler. Don't flag: an option where different callers truly need different values and the module cannot know which.
8. **Together or apart.** Fix: join methods that were split only by length. Split a method only by pulling out a subtask that reads on its own, or into two methods that each have a simpler interface than the original. Extract repeated code into one method. Don't flag: a repeated line or two, or a repeat whose extracted method would need a complicated signature. A long method that has a simple signature and reads as independent blocks.
9. **Fewer places that handle errors.** Fix, in this order: define the error away (the operation succeeds for the edge case, e.g. removing a missing item is a no-op); handle it once at a low level; let it travel to one top-level handler (a "stop this request" error, separate from fatal ones); or let it crash when recovery is not worth it. Don't flag: an error the caller needs to act correctly (a declined payment, a validation message the user must see); exposing it is right.
10. **Design it twice.** Fix: sketch a second, different option and compare the two in a few lines before choosing.
11. **Strategic, not tactical.** Fix: spend a little time now on the design the next change needs. If the shortcut must ship, mark it next to the code with what removes it.
12. **Obvious code.** Fix: pick a name that says what the value is, with its unit or format when it has one (`timeout_seconds`, `amount_cents`, `starts_at_utc`); one name per thing and one thing per name; follow the name and pattern the code already uses for the same idea.
13. **Check input where it enters.** Fix: enforce the shared type at the entry point, then look for other entry points with the same gap. In low-level code, guard only the method's own contract, in its own terms (a length, a range), not in the caller's. When the bad value is harmful only in how it is used (SQL, a shell command, HTML, a path or a URL), the fix is the safe API at that point, and the entry check is extra. Don't flag: an entry point that hands the value to a model that validates it and handles the failure; that already meets the rule. A low-level guard for input that would silently change what the method produces, such as a wrong length in a fixed layout; the guard is fine, but an entry point left open above it is still a finding. Never remove a model validation, a database constraint, a permission check, or a check where data crosses into another system because of this rule.

## Example: a shallow method (rule 1)

```ruby
class Cart
  # Shallow: the caller must know the hash layout, and the method adds nothing.
  def set_quantity(items, sku, quantity)
    items[sku] = quantity
  end

  # Deeper: Cart owns how items are stored, adds to an existing line,
  # and drops a line when its quantity reaches zero.
  def add(sku, quantity: 1)
    @items[sku] = @items.fetch(sku, 0) + quantity
    @items.delete(sku) unless @items[sku].positive?
  end
end
```

## Example: a check at the entry point and a contract below it (rule 13)

```ruby
class LabelsController < ApplicationController
  # The entry point enforces what each value is: Postcode.parse raises when the
  # text is not a postcode, Integer when it is not a whole number. One handler
  # for the whole app turns these errors into a 400 (rule 9).
  def create
    postcode = Postcode.parse(params.require(:postcode))
    weight_grams = Integer(params.require(:weight_grams).to_s, 10)
    send_data LabelLine.new.encode(postcode.to_s, weight_grams:)
  end
end

class LabelLine
  # The courier reads columns 1-5 as the postcode and 6-11 as the weight.
  # A longer postcode would move into the weight, so both widths are part of
  # this method's own contract. Whether the postcode exists is not.
  def encode(postcode, weight_grams:)
    raise ArgumentError, "postcode must be 5 characters" unless postcode.length == 5
    raise ArgumentError, "weight must fit in 6 digits" unless (0..999_999).cover?(weight_grams)

    format("%s%06d", postcode, weight_grams)
  end
end
```

## How the agents use it

- **Plan:** for a non-trivial change, compare two options (rule 10), choose with rules 1, 3, 4, 5, 7, 9 and 13, and say in one line why the choice removes more complexity than it adds.
- **Finish:** check your own diff against the red flags of rules 1, 2, 5, 6, 8, 9, 11, 12 and 13. Name each one you found and apply its fix, or say why you kept it.
- **Review:** check the diff against every rule, and look at how the changed modules work together, not at their size. Before you report a red flag, read its "Don't flag" line and skip it when that applies. Report a finding as `rule <#>: <red flag>` with `path:line`, a concrete failure scenario, and the fix.

## Guardrails a check could enforce

Some red flags can be caught by a tool instead of a reader: methods whose body is a single call with the same arguments (rule 6), near-duplicate code (rule 8; `flay` for Ruby), config options added without a default (rule 7), the number of rescue sites per module (rule 9), and generic names such as `data` or `info` in new public methods (rule 12). Turning a recurring finding into such a check is usually cheaper than catching it in every review.
