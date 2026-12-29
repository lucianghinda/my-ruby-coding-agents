---
name: readiness-to-merge
description: Use when the user wants their own open pull request made ready to merge and judged — "get #1234 ready to merge", "is my PR ready to merge", "run the merge checklist on this PR", "/readiness-to-merge 1234". Runs a simplify pass, a code review and a second-model review, fixing each round's findings without letting complexity grow; checks the commit history against the project's rules; then writes a risk analysis of what could break on merge and how you would notice, backing each risk with production evidence from the source the project names. Commits and pushes fixes to the PR's branch; never merges, approves or posts. NOT for reporting on other people's pull requests without changing them (pr-readiness-checker), and NOT for watching PR activity (pr-watch).
argument-hint: "<PR number or URL>"
---

# readiness-to-merge — get one pull request ready, and say whether it is

One PR per run. The argument is a PR number or URL; with none, use the PR of the current branch (`gh pr view --json number`), and stop if there is none. It needs `gh` logged in.

## Rules for the whole run

- **Never merge**, approve, or enable auto-merge. The run ends at a verdict; the user merges.
- **Never post** to GitHub or any tracker or chat. A PR comment is a draft in the report.
- **Work where the project says.** If its instructions keep the main checkout clean (worktrees, a devbox), work in the PR's worktree (`git worktree list`, match the PR's `headRefName`) or make one. A dirty working tree: stop and ask, someone may be working there.
- **If another agent or person is working on this branch**, say so and ask before changing it.
- **Each fix is its own commit** in the project's commit style (step 4), its message saying why. Never skip the project's git hooks.

## Project settings

The project-specific parts come from the project, not from this skill. Read, in this order: the repository's `AGENTS.md` / `CLAUDE.md` (and the user's global instructions), its contributing guide, its CI configuration. A section titled **Merge readiness** answers directly:

```markdown
## Merge readiness
- Production evidence: <agent, skill or MCP that answers questions about production>
- Before pushing: <the commands CI runs, in full>
- Commit and branch rules: <where they are, or the rules>
- Reports: <folder for the report>
```

Missing pieces fall back as each step says. Name in the report which settings came from where.

## Step 0 — Baseline

1. `gh pr view <n> --json number,title,headRefName,baseRefName,body,files,commits,statusCheckRollup`, and read the body: what the PR claims to change and why.
2. `git fetch origin`, then make sure you stand on the PR: `git branch --show-current` must print the PR's `headRefName`, and `git rev-list --count HEAD..origin/<headRefName>` must print `0` (nothing pushed that you do not have). On another branch: go to the PR's worktree, or with a clean tree run `gh pr checkout <n>`. Behind the pushed head: `git merge --ff-only origin/<headRefName>`, and stop if it refuses. Every later step reads HEAD, so on the wrong branch the whole run judges the wrong change.
3. `git log --oneline origin/<base>..HEAD` and `git diff --stat origin/<base>...HEAD`.
4. **Complexity baseline** of the changed source files (not tests):
   - Ruby: `gem exec skunk <paths>` from the app's root (Skunk reads `coverage/.resultset.json`; without it, scores rank churn x cost only, so say so). If Skunk cannot run, `gem exec flog <paths>`.
   - Other languages: the complexity tool the project names; otherwise the length and branch count of each changed function.

This baseline is the ceiling. By the end of step 3 no file may score higher unless the report names the rise and why no simpler fix existed.

## Step 1 — Simplify, and fix

Run the `simplify` skill on the diff against the base (Claude Code's built-in `simplify`, or this plugin's bundled [simplify](../simplify/SKILL.md) skill in AGY CLI and Codex). Otherwise review the diff yourself for reuse, needless indirection and dead code, and only that. Apply the fixes, run the covering tests, commit each kind of fix on its own.

## Step 2 — Code review, and fix without adding complexity

Two reviews, because they look for different things:

1. **The PR review of this gem, always.** It needs `my-ruby-coding-agents` on PATH and the `pr-reviewer` agent installed in the project or for the user. If either is missing, stop before any fix and tell the user to run `gem install my-ruby-coding-agents` and `my-ruby-coding-agents install` (or `install --user`); do not skip this review or stand in another reviewer for it. Review the local branch, not `--pr <n>`: `review prepare --pr` stops unless HEAD is the PR's pushed head, and step 1 has put local commits on top of it. In the PR's worktree:

   ```bash
   body="$(mktemp)" && gh pr view <n> --json body --jq .body > "$body"
   my-ruby-coding-agents review prepare --base origin/<base> \
     --title "$(gh pr view <n> --json title --jq .title)" --description-file "$body"
   ```

   `--base` reviews every commit from the merge base to HEAD, the unpushed fixes too; the title and description make it judge the PR's own text instead of the commit messages. Then start one `pr-reviewer` per brief that `my-ruby-coding-agents review next <bundle>` prints, each with a fresh context, and repeat `review next` until every run has a result; then `my-ruby-coding-agents review verdict <bundle>`. It checks what a bug hunt does not: that the description states the problem, that the diff solves only that problem, which business rules the tests would let someone remove (`business_rules`), the project's guidance files, safety change types and size, plus logical correctness in up to three runs. This first verdict (`approve`, `needs_human`, `request_changes`) is the list of what to fix; the verdict that counts is taken again after the fixes (see "PR review again"). Size and safety hits are not fixed here and do not decide anything in this skill: they go into the closing assessment as risks. A missing problem statement is fixed by proposing a PR description for the user to apply (`gh pr edit` posts, so it waits for them).
2. **A bug-hunting review**: the `code-review` skill at `high` when the tool has it (never its most expensive levels unless the user asks), or this plugin's bundled [code-review](../code-review/SKILL.md) skill in AGY CLI and Codex. Without either, hand the diff and the PR body, not your conclusions, to a fresh reviewer (`coherence-reviewer`, plus `security-reviewer` when the change touches a trust boundary). In Claude Code, when these agents come from the `my-agents` plugin, start them by their full names, `my-agents:coherence-reviewer` and `my-agents:security-reviewer`: the short name of a plugin agent is rejected.

When findings from the two overlap, fix once. For each finding:

- Real: the smallest fix; re-measure that file. If the score rose, try a simpler fix first (a guard instead of a branch, reuse instead of a new helper); keep the rise only when none exists, and note it.
- Not real: one line in the report on why.
- A `business_rules` finding of type `missing_protection` or `weak_assertion`: the fix is the test, not a code change. Write the smallest test the finding names, in the project's test style, with real records rather than a stub of the condition under test. Then prove it guards the rule: make the mutation from `failure_scenario` in the code, run the test and see it fail, and undo the mutation (check `git diff` shows only the new test). A test that passes with the mutation in place protects nothing; rewrite it or report the gap as open. Commit the tests of one rule together.
- A `business_rules` finding of type `ambiguous_requirement`: do not guess. It goes to the user as a question, and the rule stays under "Rules without a test" until they answer.

Run the covering tests; commit per finding, or per group of the same kind.

## Step 3 — Second-model review, and fix keeping it simple

A review by a different model catches what the first one shares blind spots on:

- **In Claude Code with the Codex plugin installed**: its `/codex:review` command cannot be called from a skill, so run its script directly, in the foreground:

  ```bash
  node "$(ls -d ~/.claude/plugins/cache/openai-codex/codex/*/ | sort -V | tail -1)scripts/codex-companion.mjs" review --wait --base origin/<base>
  ```

- **In AGY CLI, or in Claude Code without the Codex plugin, when `codex` is on `PATH`**: run `codex review --base origin/<base>` directly in the foreground.
- **In Codex**: do not run `codex review`; that is the same model reviewing its own work. Use another model the user has set up, for example `claude -p`.
- **Elsewhere**: use whatever second model the user has set up (for example `claude -p` from AGY CLI when `codex` is not installed). With none, say so in the report and go on; do not stand in another reviewer silently. Treat findings as in step 2.

## Step 4 — Commit history against the project's rules

Read every commit on the branch: `git log --format='%h%n%B%n----' origin/<base>..HEAD`. Check against the project's rules; where it has none, against these:

1. **Title**: conventional commits, `type(scope): subject`. When the project uses tickets, the ticket id is in the title where its rules put it, and work without a ticket is a finding.
2. **Branch name** follows the project's pattern, when it has one.
3. **Atomic and meaningful**: each commit is one change, and read in order the commits tell the story of what changed and why. No `wip`, `fixup`, `address review`, `oops`, merge-from-base commits, and no commit that undoes an earlier one on the same branch.
4. **The message explains why**, briefly, for any developer or agent reading it later, and names any quirk, hack or thing the next person needs to know. Short but explicit; when the two pull apart, explicit wins. A message that only restates the diff is a finding.
5. **Trailers** the project requires (co-authors, sign-off) are present.

Fix without changing the final tree, and without an editor. First `old=$(git rev-parse HEAD)` and `base=$(git merge-base HEAD origin/<base>)`. Rebase onto `$base`, never onto `origin/<base>`: that also replays the branch on newer base commits, which changes the tree.

- **A new change that belongs in an earlier commit**: `git commit --fixup=<sha>`, then `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash "$base"`.
- **Commits that already exist** (rule 3: `wip`, `oops`, an undo pair, a merge from the base) **or a message to rewrite**: `--fixup` cannot fold a commit that exists, and `--fixup=reword:` opens an editor. Write the rebase todo to a file yourself, oldest commit first, starting from `git log --reverse --no-merges --format='pick %h %s' "$base"..HEAD`:

  ```text
  pick 1a2b3c4 feat(orders): add the export
  fixup 5d6e7f8 wip
  exec git commit --amend -q -F <message file>
  drop 9a8b7c6 add debug output
  drop 0f1e2d3 Revert "add debug output"
  ```

  `fixup` folds a commit into the one above it and drops its message (move the line under its target). `exec git commit --amend -q -F <file>` gives the commit above it the message you wrote to that file. An undo pair is two `drop` lines. A merge from the base has no line: the rebase replays the branch without it. A commit with no line is dropped, so keep a line for every commit that stays. Then `GIT_SEQUENCE_EDITOR="cp <todo file>" git rebase -i "$base"`.

After any rewrite, `git diff "$old" HEAD` must print nothing. If it prints something, or the rebase stops on a conflict: `git rebase --abort` while it is still running, else `git reset --hard "$old"`, and report that commit as a history finding for the user instead of forcing it.

## PR review again, on what will be pushed

The verdict of step 2 was taken before the fixes, so it says nothing about the branch as it is now. Run the gem's PR review again on the final local head: the same `review prepare` command as in step 2 (it writes a new bundle for the new head; when you proposed a new PR description, pass that file as `--description-file` and say so in the report), every run `review next` lists, then `review verdict`. Read its table check by check, not its one-word verdict; that word is for a reviewer who gates on size, and here the user wants an assessment:

- **A blocking finding** (problem statement, alignment, logical correctness, a `business_rules` defect, expert guidance): fix it as in step 2, then run this section again. After two rounds that still end here, stop fixing: it stays open, and an open blocker is `Not ready`.
- **A safety path or change type**: not a blocker here. It goes into the assessment as "wants a human look", with the reason.
- **Size over the limit**: not a blocker and not a verdict here. It goes into the assessment as one risk factor, with the number.
- **A `business_rules` gap still open** (a `should` finding): not a blocker. It goes into the assessment under "Rules without a test".
- **A missing or invalid result**: run that check again. If it still has none, it goes under "not checked".

## Push

Before pushing, run what CI runs, in full: the project's "Before pushing" commands, else the jobs in its CI configuration that can run locally (linters, type checks, mutation or coverage gates), else its test suite. A linter alone is not enough; CI's other gates are what fail.

Then push. A rewritten history needs `--force-with-lease`: **ask the user before force-pushing** a branch someone else may have pulled or reviewed. Watch the checks (`gh pr checks <n>`) to the end. A failure goes back to the step that caused it. A failure in code the PR does not touch: re-run it once; if it passes, report it as a flake with the job name.

## Step 5 — Risk analysis: what could break, and how we would know

Hand the final diff and the PR body to a fresh adversarial reviewer for concrete ways the change fails in production; do not give it your conclusions. Then write the risk table yourself. For each risk:

- **What breaks, for whom**: the flow, who uses it (users, admins, other services, background jobs), and how far it spreads.
- **How it would happen**: the input, data shape, deploy order, in-flight job, cached client or old app version that triggers it. Always consider: data already in production that the new code reads differently; jobs queued by the old code and run by the new; clients in the field calling the old contract; migrations and their locks and backfills; feature flags and their production values; callers outside the diff (search for them).
- **How we will know**: the exact signal that would fire — an error tracker issue, a log line, a metric, a dashboard, an alert — named so someone can find it, and how soon it would show.
- **Blind spot**: when nothing would tell us, say so plainly, and propose the cheapest signal to add and whether it belongs in this PR.
- **Rollback**: whether a revert is safe (migrations, data written in a new shape, calls already made to other systems).

## Step 6 — Back the risks with production evidence

Find the source, in this order:

1. The project's **Merge readiness → Production evidence** setting.
2. An installed agent or skill whose description says it answers questions about production (logs, traces, metrics, the production database).
3. A connected observability tool (an error tracker, logs, metrics, APM).
4. None: every risk says "no production data: no source configured", and the verdict says the analysis rests on reading the code alone. Never estimate numbers.

Ask the source, per risk:

- how much production traffic goes through the changed path today (requests, jobs, users per day, over the last one to two weeks);
- the error rate of that path now, so a change after merge is visible;
- whether the signal from step 5 exists today (the log line, metric or attribute is really emitted), and the query or dashboard to watch;
- the production data the risk depends on (rows in the old shape, jobs in flight, old client versions still calling).

Put each number next to its risk with its source (query, dashboard, time range). A risk the source cannot speak to says "no data" and why. Re-grade with the numbers: a path with no traffic drops; a path with users and no signal rises. A risk too big for this PR to carry is a valid verdict.

## Report and assessment

Write the report to the project's **Reports** folder, else `$NOTES_FOLDER/readiness/pr-<n>.md` when `NOTES_FOLDER` is set, else show it in the reply. Never into the repository unless the project says so. It holds:

1. What each review found, what was fixed (commit sha), what was declined and why; the gem's PR review table before and after the fixes; each test added for a `business_rules` finding, with the mutation it was seen to catch.
2. Complexity before and after, per file; every rise named.
3. Commit history: the findings and what was rewritten.
4. The risk table with its production numbers and sources, blind spots and rollback.
5. A watch list for after the merge: what to look at, where, and the threshold that means "act".
6. A draft PR comment, in a code block, covering the assessment, 4 and 5.

Close the report, and the reply, with a short assessment based on risks and possible bugs:

```markdown
## Assessment: Ready | Ready, watch these | Not ready
- **Possible bugs**: each finding still open, as `path:line` and what breaks. A blocker still open is what makes this `Not ready`. None open: say so.
- **Wants a human look**: each safety path or change type the change touches, and why (a migration a revert does not roll back, an access rule, a dependency).
- **Rules without a test**: each `business_rules` gap still open, as `path:line`, the rule, and the change that would leave the tests green; each ambiguous requirement as its question. None: say so. This is from reading the code, not measured coverage.
- **Size**: <n> changed lines (the review's limit is <limit>). One risk factor, not a verdict: the larger the change, the less any review catches.
- **Not checked**: what did not run or had no data (no second model, a check with no result, no production source, paths no test covers).
```

`Not ready` only for something that can break: an open blocker, a failing check on CI, or a risk from steps 5 and 6 too big for this PR. Size and a safety area never decide it alone; they raise how carefully the user should read the rest. `Ready, watch these` names the signals and for how long.

End by telling the user what only they can do: review and merge, approve a force-push, or decide something the risk analysis raised.
