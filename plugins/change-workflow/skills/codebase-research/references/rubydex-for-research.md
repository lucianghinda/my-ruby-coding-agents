# Getting the structure right in a Ruby repo

Two questions a research document has to answer with facts rather than impressions:

- **What is this connected to?** Who calls it, what it calls, what it inherits behaviour from, what
  inherits from it, and how many places name it at all.
- **What reaches it without naming it?** In a Rails app of any age this is a lot of code, and it is
  invisible to every index.

The three levels of evidence and how much each is worth are in `evidence-rules.md`. This file is
how to produce them.

## The gem

The rubydex **gem** exposes
`Document#method_references`, where each call site carries a resolved receiver type — combine that
with the line span of every method definition and you get real caller → callee edges. This package
ships that as one script.

```bash
ruby "$PKG/scripts/call_graph.rb" --repo "$REPO" \
  --target 'Billing::RenewSubscription'
```

It needs the gem installed, but not a bundle and not a particular working directory: it chdirs to
`--repo` itself, because `index_workspace` asks Bundler for the workspace's gem paths and Bundler
reads the Gemfile from the process working directory. Plain `ruby` from anywhere works. Avoid
`bundle exec` — it sets `BUNDLE_GEMFILE`, which wins over the working directory, so pointing
`--repo` at a different repo than the bundle reads the wrong lockfile. Indexing a large Rails app takes
about six seconds, so just run it rather than caching anything.

Target forms:

| You write | It means |
|---|---|
| `Foo::Bar` | every method on the class; defaults to edges crossing the class boundary |
| `Foo::Bar.baz` | one class method |
| `Foo::Bar#baz` | one instance method |
| `#baz` / `.baz` | every method of that name, whatever the receiver |

Add `--internal` when the behaviour you are describing lives in the class's own private helpers —
an ordering rule split across two of them, a guard clause, a memoised lookup. In that case the
internal edges *are* the behaviour, and the default view hides them. Merge both outputs.

## What to read out of the output

Four things, every time, and each is a sentence in the document rather than a number in a table:

1. **The callers.** These are the code paths that depend on the current behaviour. For research the
   point is not "these have to change" — that is the plan's job — it is *"this is what currently
   relies on it behaving this way"*.
2. **The ancestors.** A method you think belongs to a class may be provided by a concern several
   ancestors up, shared with everything else that includes it. That is a fact about the design and
   it changes what the area even is.
3. **The descendants.** Each one either overrides the behaviour or inherits it. A long list means
   the behaviour is a contract, not an implementation detail.
4. **The spec count, in both directions.** A high count means the behaviour is load-bearing and
   pinned. **Zero is a finding, not reassurance** — it means nothing currently protects the
   behaviour you are describing.

## The trap that will bite you

**`Foo.new(args).call` attributes the edge to `.new`.** That is the only part of the chain with a
resolved receiver, so targeting `Foo::Bar#call` — the method that actually holds the behaviour —
reports no callers at all, while its real callers sit under `Foo::Bar.new`. In a codebase of service
objects that is most of them.

**Target the class, not the method**, and read a `.new` edge as reaching whatever the caller chains
onto it. If you do target a method and get nothing, the script prints the sibling methods reached
from outside the class, `.new` first, and says so — but the habit is what saves you.

## What no index can see

An edge exists only where rubydex **resolved the receiver's type** and the call site sits **inside a
`def`**. So it finds an explicit constant receiver (`Foo::Bar.call`, `Invoice.where`) and a
receiver whose type it knows from a Sorbet signature or an `attr_reader`. It misses a call on a
plain local variable of unknown type, and every call site outside a method definition — RSpec
`describe` / `it` blocks, class bodies, initialisers, migrations. **Specs are largely invisible to
this tool**, which is exactly why the constant-level layer still matters.

**"None resolved" means "none the index can prove", never "nothing calls this."** Write it that way
in the document. The script prints how many times the bare name occurs in Ruby files, so "none
resolved" can come with a number instead of only a caveat.

## The string sweep

Run a literal search on the class name, the method name, and the underscored form, and check each
of these. Label everything found here as string-found.

- **Listeners and event subscribers** wired by event name in config rather than by constant.
- **Background jobs** enqueued by string class name, or scheduled from YAML or cron.
- **`send` / `public_send` / `constantize` / `const_get`** and anything else building a name at
  runtime. rubydex records `Foo.send(:call)` under the name `send`, never `call`, so it appears as
  a `Foo.send` edge rather than as a caller of the method. Targeting the class rather than the
  method makes those visible — one reason to always run a bare class target too. Count them rather
  than guessing: `git grep -c 'send(:' -- '*.rb'` (hundreds of sites in a large app; recount, do
  not cite this number).
- **The `Foo.()` form**, which is `Foo.call(...)` with the name elided. rubydex does not record it
  at all: there is no method-name token, so no method reference is produced. Sweep it yourself:
  `git grep -n -E '[A-Za-z_0-9)\]]\.\(' -- '*.rb'` (often a single site — this one
  moves a lot, so run it).
- **Single-table inheritance and polymorphic associations** — the `type` column holds a class name
  as data, so old rows can name a class no code references.
- **Serializers and API entities** exposing a field by convention, so a method rename silently
  changes an API response.
- **Feature flags** choosing between two paths. The branch that is off today still ships, and its
  behaviour is part of the map.
- **Database views, SQL strings, raw queries** naming the table or column directly.
- **Factories and fixtures** setting the attribute in question.

## Writing it into the document

Plain indented text, not a picture. It has to survive being read in a terminal by someone who has
never seen this code. Give every node a path and a line, and keep the three levels visibly apart.

```
Billing::Actions::Reactions::PlanChanged.new    packs/billing/app/actions/reactions/plan_changed.rb:<line>

  called by (method-level, resolved)
    Plans::UpdatePlan#update_subscriptions              packs/plans/app/services/plans/update_plan.rb:<line>
    Plans::Internal::AssignPlanAttributes#update_subscriptions   packs/plans/app/services/plans/internal/assign_plan_attributes.rb:<line>

  reaches (method-level, resolved)
    Billing::Actions::Internal::CancelSubscriptions.new      .../reactions/plan_changed.rb:<line>

  inherits #call from
    ApplicationAction                              app/actions/application_action.rb:<line>

  named by (constant-level)
    9 specs under packs/billing/spec/ — 3 assert the behaviour described above
    2 non-spec files the type resolver did not reach: <path:line>, <path:line>

  found by string search only
    config/subscribers.yml:<line>                           subscribes plans.plan_changed by name
```

Then **three sentences in plain words**: what the shape shows, which connection a reader would not
have guessed, and what is currently unprotected by specs. The diagram is the evidence; the
sentences are what people take away.

## Common mistakes

| Mistake | What happens | Do this instead |
|---|---|---|
| Reading "no resolved edges" as "unused" | The document tells the reader nothing depends on live code | Report the occurrence count the script prints, then run the string sweep |
| Asking about `Foo#call` on a service object | No edge lands on it; the callers sit under `Foo.new` | Target the class |
| Running under `bundle exec` with `--repo` elsewhere | `BUNDLE_GEMFILE` wins, so it reads the wrong repo's lockfile | Plain `ruby`, any working directory |
| Targeting a name you guessed | No edges, and a wrong conclusion | The script suggests near matches; confirm the exact name in the source |
| Reading the callers and skipping the ancestors | The document describes a concern's behaviour as if it belonged to one class | The script prints in-repo ancestors — read them |
| Drawing the graph and stopping | A diagram nobody can act on | Follow it with the three sentences |
