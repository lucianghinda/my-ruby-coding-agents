# The quality bar

Run this against your own draft after the self-check and before anyone else reads it. Every
question gets an explicit answer. "Not applicable, because …" is a valid answer; a blank is not.
The self-check asks whether the document is complete; this asks whether the design is right.

## 1. Minimum change

The default failure of a plan is being bigger than the problem.

- Can you delete any step and still satisfy the goal? If yes, delete it.
- Does anything in the plan already exist in this repo? Search before you write. Re-implementing a
  rule that already lives in a service, a scope, or a predicate is the most-repeated review
  finding there is. Name what you found and where, even when you found nothing — "I checked X, Y,
  Z and there is no existing thing that does this" is a real part of the plan.
- Is any part of the plan there for a case nobody has asked for? Cut it and note it as deferred.
- Does the plan add a new abstraction? Each one has to earn its place against "a plain method on
  the object that already owns the data".
- Is this one merge request? A migration ships alone. A change that needs a flag flipped is at
  least two. Say how many, and in what order.
- **Found the same bug somewhere nobody asked you to fix?** Do not quietly widen the plan, and do
  not quietly drop it. Name it in the risks section with its path, say whether leaving it is safe,
  and recommend either a follow-up ticket or including it — then let the reader choose. Silently
  fixing it makes the diff bigger than the ticket; silently ignoring it wastes the only time anyone
  was going to look at that code.

## 2. Design and object placement

- **Does the behaviour sit on the object that owns the data?** If a service reaches into a model
  to compute something from that model's own fields, the method belongs on the model.
- **Does each new object have one responsibility you can say in one sentence without "and"?**
- **Is the object named for what it is?** A name has to map to something real in the domain. If
  you cannot explain the name without inventing a concept, rename it.
- **Is it in the right layer?** Controllers translate requests, models hold rules about their own
  data, services coordinate across objects, jobs move work off the request. A callback that does
  what the caller should do is a bug waiting to happen.
- **Does the shape match how this repo builds this kind of object?** Find a comparable existing
  object and cite its path. If your object does not look like it, either follow it or say why
  this case is different.
- **Would deleting the abstraction make the code simpler?** If yes, delete it.

## 3. This repository's own rules

- Which written guidelines apply to this change? Find them; do not guess. Start at the repo's own
  index of guidelines if it has one, then the specific files it routes this kind of change to.
- Name the files you read in the plan. A plan that says nothing about guidelines has not read
  them, and a reviewer will notice.
- **When there are no written guidelines, the rules are still there — they are just executable.**
  Read them off the code: the test framework and the assertion style actually used, what the
  Gemfile does and does not allow, whether files carry type sigils, what the lint config enforces,
  and the shape of the two or three closest existing objects. Write those down as the conventions
  you are holding the change to, with paths. "This repo has no guidelines" is almost never true and
  is never a useful answer.
- Where a general Ruby or Rails habit conflicts with what this repo declares, **the repo wins**.
- Which repo-specific guardrails does the change trip — feature flags, permissions, migrations,
  bulk writes, background jobs, listeners, soft deletes, external vendor calls, API contracts?
  Each of those usually has its own written rule.

## 4. Observability — and its cost

Three questions the change must answer once it is live:

1. **Does it work?**
2. **How often does it run?**
3. **How many succeed and how many fail?**

For each: name the exact log line, metric, or analytics event that answers it, using **only the
mechanism this repo already uses** — find it in the code and cite a path. Do not invent a new
instrumentation approach in a plan whose purpose is something else.

Now the other side, which matters just as much:

- **Instrumentation is code.** Every line of it is read by the next person. A method whose logic
  is buried under logging is worse than one you cannot chart.
- **Log at the boundary, not at every step.** One structured record at the decision point beats
  six breadcrumbs through the middle.
- **Do not log what the database already knows.** If the outcome is a row, the row is the record.
- **Never log secrets or personal data**, and check what the object you are logging serialises to.
- If you cannot say which question a log line answers, drop it.

## 5. Debuggability

Observability is about the aggregate; this is about the single bad case. Someone will bring you
one record and ask what happened to it.

- Can they find it? The record's identifier has to appear in whatever the change writes.
- Can they tell **which branch ran**? When the change adds a condition — a flag, a permission, a
  boundary — the outcome alone does not say which way it went. Record the reason, not just the
  result.
- **When it fails, does the failure say why?** A rescue that swallows an error, or an error
  message that names no identifier and no cause, turns a five-minute question into a day.
- **Does anything fail silently or fail open?** If the change skips work when something is
  missing, that skip has to be visible. A silent fail-open is the single hardest bug class to find
  later.
- Can someone reproduce the decision locally from what is written down?

## 6. Readability

- Would the newcomer understand the finished code without the plan next to them?
- Are the names the ones the domain uses, or names you invented for this change?
- Is there a comment explaining **what** the code does? Delete it — the code says that. Comments
  earn their place only by explaining **why**: a non-obvious reason, a gotcha, a deliberate
  decision. Do not put a ticket number in a comment just because the work happened under that
  ticket.
- Is any method doing two things? Say so in the plan rather than discovering it while coding.
- Is the document itself readable? Could a newcomer act on each sentence without asking you a
  question, and would they have to look anything up to understand it?

## 7. The tests that already exist

Most of this document asks what the change should do. This section asks what the current test suite
already claims — and it is the one people skip, because tests feel like the last step rather than a
constraint on the plan.

- **Which existing test pins the behaviour you are changing?** Name it with a path. If you cannot
  find one, say so: you are changing behaviour nothing tests, and the plan owes a test for the old
  behaviour as well as the new.
- **Which of those tests will now fail?** Those are expected failures, and the plan should say so, or
  a reviewer reads them as a broken change.
- **Which will keep passing when they should not?** This is the dangerous one. A test that asserts a
  literal string, a count, or a serialised blob can go on passing while the behaviour around it
  becomes the opposite of what the test's name claims. Read each pinning test and ask: *would this
  still pass if the change were wrong?* If yes, the test needs strengthening in the same plan.
- **Does a spec set up the world in a way your change invalidates** — a factory that always sets the
  column you are making conditional, a flag stubbed on for the whole file?

When the repo has its own skills for test truth or test shape, use them for the "would this test
still pass if the change were wrong?" question and for the shape to follow.

## 8. The rest of it

- **Chesterton's fence.** If the change removes, weakens, or bypasses an existing check,
  validation, default, scope, or guard, say why that thing is there. If you cannot, that is a
  blocking question, not a caveat.
- **Fail safe.** When a guard can be wrong in two directions, over-blocking and under-blocking are
  not symmetric. Say which way you chose and why.
- **The second write.** What happens when the change runs twice on the same record? Most plans
  answer only for the first time.
- **Existing rows.** New rules meet old data. Say what happens to rows that were written before
  this change.
- **Concurrency.** Two of these at once — is that possible, and what happens?
- **Backwards compatibility.** Does an old client, an in-flight job, or an already-enqueued
  message still work during the deploy?
